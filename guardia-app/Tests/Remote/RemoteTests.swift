import Foundation

/// An app with a socket. It answers every line with its state, in two halves; "mute" says nothing after
/// the first state, "deaf" doesn't quit when it is asked to, "crash" ends at the second message.
func serve(_ path: String, _ how: String) -> Never {
    signal(SIGPIPE, SIG_IGN)
    if how == "deaf" { signal(SIGTERM, SIG_IGN) }
    let s = socket(AF_UNIX, SOCK_STREAM, 0)
    var a = sockaddr_un(); a.sun_family = sa_family_t(AF_UNIX)
    withUnsafeMutableBytes(of: &a.sun_path) { b in path.utf8.enumerated().forEach { b[$0.offset] = $0.element } }
    unlink(path)
    let ok = withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(s, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
    guard ok == 0, listen(s, 4) == 0 else { exit(3) }
    var heard: [String] = []
    while true {
        let c = accept(s, nil, nil)
        guard c >= 0 else { exit(4) }
        var rest = "", buf = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = read(c, &buf, buf.count)
            if n <= 0 { break }
            rest += String(decoding: buf[..<n], as: UTF8.self)
            while let i = rest.firstIndex(of: "\n") {
                let m = (try? JSONSerialization.jsonObject(with: Data(rest[..<i].utf8))) as? [String: Any]
                rest = String(rest[rest.index(after: i)...])
                heard.append(m?["do"] as? String ?? "?")
                if how == "mute", heard.count > 1 { continue }
                if how == "crash", heard.count > 1 { exit(7) }
                let out = [UInt8](try! JSONSerialization.data(withJSONObject: ["pid": Int(getpid()), "heard": heard])) + [10]
                _ = out[..<9].withUnsafeBytes { write(c, $0.baseAddress, $0.count) }
                usleep(20000)
                _ = out[9...].withUnsafeBytes { write(c, $0.baseAddress, $0.count) }
                if heard.last == "quit", how != "deaf" { close(c); usleep(150_000); exit(0) }     // the line goes before the process
            }
        }
        close(c)
    }
}

private func wait(_ seconds: Double = 4, until ok: () -> Bool) -> Bool {
    let end = Date(timeIntervalSinceNow: seconds)
    var turns = 0.0
    // on a busy Mac this program itself may stand still for seconds: that is no time for the app
    while !ok() { if Date() > end, turns * 0.02 > seconds { return false }; RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)); turns += 1 }
    return true
}

/// One app, its folder and what it told.
private final class Try {
    let folder: URL, socket: String, app: RemoteApp
    var phases: [RemoteApp.Phase] = [], heard: [String] = [], pid: pid_t = 0
    init(_ name: String) {
        folder = scratch.appendingPathComponent(name)
        socket = FileManager.default.temporaryDirectory.appendingPathComponent("gt\(getpid())\(name).s").path      // 104 characters at most
        app = RemoteApp(name: "it", folder: folder, logs: folder.appendingPathComponent("logs"))
        app.patience = 0.5; app.warmUp = 2; app.grace = 0.5
        app.onChange = { [unowned self] in phases.append(app.phase) }
        app.onMessage = { [unowned self] m in heard = m["heard"] as? [String] ?? []; pid = pid_t(m["pid"] as? Int ?? 0) }
    }
    func register(_ run: [String]) {
        let d = try! JSONSerialization.data(withJSONObject: ["run": run, "cwd": "/", "socket": socket])
        try! d.write(to: folder.appendingPathComponent("it.json"), options: .atomic)
    }
    func register(how: String) { register([URL(fileURLWithPath: CommandLine.arguments[0]).path, "--serve", socket, how]) }
    func become(_ p: RemoteApp.Phase, _ what: String, seconds: Double = 4, line: Int = #line) {
        check(wait(seconds) { app.phase == p }, "\(what): is \(app.phase), wanted \(p), after \(phases.suffix(4))", line: line)
    }
    var alive: Bool { pid > 0 && kill(pid, 0) == 0 }
    func done() { app.stop(); _ = wait { app.phase != .stopping }; unlink(socket) }
}

func remoteTests() {
    // never installed, then it registers: seen without anybody asking
    let a = Try("a")
    a.app.begin()
    equal(a.app.phase, .missing, "nothing registered")
    a.app.start(); equal(a.app.phase, .missing, "nothing to start")
    a.register(how: "well"); a.become(.off, "registered")
    a.app.start(); a.become(.on, "started")
    equal(a.phases, [.off, .starting, .on], "the way there")
    equal(a.heard, ["hello"], "greeted once; the message came in two halves")
    a.app.send("hold", true); a.app.send("option", 3, name: "multipv")
    check(wait { a.heard.count == 3 }, "commands arrive in order: \(a.heard)")
    let first = a.pid
    a.app.restart()
    check(wait { a.app.phase == .on && a.pid != first }, "off and on again, once the old one has really ended")
    equal(a.phases.suffix(4), [.stopping, .off, .starting, .on], "the way of a restart")
    a.app.stop(); a.become(.off, "stopped")
    check(!a.alive, "and the process is gone")
    check(FileManager.default.fileExists(atPath: a.socket), "its socket stayed behind")
    a.app.start(); a.become(.on, "a socket left behind doesn't stop a start")

    // Guardia is started again while the app runs; then the app ends by itself
    let b = RemoteApp(name: "it", folder: a.folder, logs: a.folder)
    var told = 0
    b.onMessage = { _ in told += 1 }
    a.done()
    let other = Process(); other.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]); other.arguments = ["--serve", a.socket, "well"]
    try! other.run()
    check(wait { FileManager.default.fileExists(atPath: a.socket) }, "started by somebody else")
    usleep(50000)
    b.begin()
    check(wait { b.phase == .on && told > 0 }, "found when it already runs")
    kill(other.processIdentifier, SIGKILL)
    check(wait { b.phase == .off }, "gone, and that is no fault of the island")
    unlink(a.socket)

    // it hangs: said so, and it can still be stopped
    let c = Try("c")
    c.app.begin(); c.register(how: "mute"); c.become(.off, "c")
    c.app.start(); c.become(.on, "c on")
    c.app.send("live", true); c.become(.failed(.silent), "no answer", seconds: 1.5)
    check(c.alive, "it still runs")
    c.app.stop(); c.become(.off, "made to end")
    check(!c.alive, "really gone")
    c.done()
    let d = Try("d")
    d.app.begin(); d.register(how: "deaf"); d.become(.off, "d")
    d.app.start(); d.become(.on, "d on")
    d.app.stop(); d.become(.off, "even one that ignores everything", seconds: 5)
    check(!d.alive, "really gone too")
    d.done()

    // it ends when it shouldn't
    let e = Try("e")
    e.app.begin(); e.register(how: "crash"); e.become(.off, "e")
    e.app.start(); e.become(.on, "e on")
    e.app.send("live", true); e.become(.failed(.ended), "crashed")
    e.app.start(); e.become(.on, "and started again")
    e.done()

    // one that something else starts, as `open` does: that ends at once, and well
    let g = Try("g"), me = URL(fileURLWithPath: CommandLine.arguments[0]).path
    g.app.begin()
    let entry: [String: Any] = ["run": ["/bin/sh", "-c", "'\(me)' --serve '\(g.socket)' well & exit 0"], "socket": g.socket, "detached": true]
    try! JSONSerialization.data(withJSONObject: entry).write(to: g.folder.appendingPathComponent("it.json"), options: .atomic)
    g.become(.off, "g")
    g.app.start(); g.become(.on, "started by another")
    let was = g.pid
    g.app.restart()
    check(wait { g.app.phase == .on && g.pid != was }, "off and on again")
    g.app.stop(); g.become(.off, "stopped, though it is no child of ours")
    check(!g.alive, "gone")
    g.done()

    // opened by hand: it writes its file a moment before its socket listens, and nothing in the folder changes after that
    let h = Try("h")
    h.app.begin(); h.register(how: "well"); h.become(.off, "h, not listening yet")
    _ = wait(0.4) { false }
    let late = Process(); late.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]); late.arguments = ["--serve", h.socket, "well"]
    try! late.run()
    h.become(.on, "found all the same")
    h.done()

    // its page is opened: it starts by itself, but not what has failed
    let i = Try("i")
    i.app.begin(); i.app.wake(); equal(i.app.phase, .missing, "nothing to wake")
    i.register(how: "well"); i.become(.off, "i")
    i.app.wake(); i.become(.on, "awake")
    i.done()
    i.register(["/nowhere/python"]); _ = wait(0.3) { false }
    i.app.start(); i.become(.failed(.gone), "moved")
    let ways = i.phases.count
    i.app.wake(); _ = wait(0.2) { false }
    equal(i.phases.count, ways, "a failure waits for a press")

    // it can't start
    let f = Try("f")
    f.app.stop(); equal(f.app.phase, .missing, "nothing to stop")
    f.app.begin(); f.register(["/bin/sh", "-c", "echo running already; exit 0"]); f.become(.off, "f")
    f.app.start(); f.become(.failed(.elsewhere), "another copy runs")
    check(((try? String(contentsOf: f.folder.appendingPathComponent("logs/it.log"), encoding: .utf8)) ?? "").contains("running already"), "what it said is in the log")
    f.register(["/bin/sh", "-c", "exit 1"]); _ = wait(0.3) { false }
    f.app.start(); f.become(.failed(.ended), "ends at once")
    f.register(["/nowhere/python"]); _ = wait(0.3) { false }
    f.app.start(); f.become(.failed(.gone), "it was moved")
    f.register(["/bin/sleep", "30"]); _ = wait(0.3) { false }
    f.app.start(); f.become(.failed(.late), "starts, but can't be reached")
    f.app.stop(); f.become(.off, "stopped all the same")
    try! "{".write(to: f.folder.appendingPathComponent("it.json"), atomically: true, encoding: .utf8)
    f.become(.missing, "a broken file is no app")
}
