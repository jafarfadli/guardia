import Foundation
import Network

// Another app of yours that the island drives. It has written ~/.guardia/remotes/<name>.json: how to
// start it and where its local socket is. Over that go JSON messages, one per line: its state comes in,
// commands go out, and every command is answered with the state, so silence means that it hangs.
// Nothing asks around: the folder is watched, and the app writes its file again whenever it starts.
final class RemoteApp {
    enum Phase: Equatable {
        case missing                // it never said where it is
        case off, starting, on, stopping
        case failed(Problem)
    }
    /// silent: hangs. ended: went away by itself. elsewhere: another copy runs, without a socket.
    /// late: started, but can't be reached. gone: can't be started.
    enum Problem: Equatable { case silent, ended, elsewhere, late, gone }
    struct Entry: Decodable, Equatable {
        let run: [String]; let cwd: String?; let socket: String
        /// `run` only starts it and ends at once, as `open` does.
        let detached: Bool?
    }

    let name: String
    private(set) var phase = Phase.missing { didSet { if phase != oldValue { onChange?() } } }
    var onChange: (() -> Void)?
    var onMessage: (([String: Any]) -> Void)?
    /// Seconds: for an answer, to start, and to end by itself before it is made to.
    var patience = 3.0, warmUp = 25.0, grace = 6.0

    private let folder: URL, log: URL
    private var entry: Entry?
    private var watch: DispatchSourceFileSystemObject?
    private var line: NWConnection?, open = false, rest = Data()
    private var process: Process?
    private(set) var pid: pid_t = 0
    private var alarm: DispatchWorkItem?      // one at a time: the phase says what for
    private var again = false                 // start once it has ended

    static let home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".guardia/remotes")
    static let logs = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Guardia")

    init(name: String, folder: URL = RemoteApp.home, logs: URL = RemoteApp.logs) {
        self.name = name; self.folder = folder; log = logs.appendingPathComponent(name + ".log")
    }
    deinit { watch?.cancel(); line?.cancel(); alarm?.cancel() }

    // ------------------------------------------------------------------ finding it
    /// Looks now, and again whenever something in the folder changes.
    func begin() {
        guard watch == nil else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let fd = Darwin.open(folder.path, O_EVTONLY)
        if fd >= 0 {
            let w = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
            w.setEventHandler { [weak self] in self?.look(); self?.seek() }
            w.setCancelHandler { close(fd) }
            w.resume()
            watch = w
        }
        look()
    }

    private func look() {
        let file = folder.appendingPathComponent(name + ".json")
        entry = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Entry.self, from: $0) }.flatMap { $0.run.isEmpty ? nil : $0 }
        guard line == nil else { return }
        if entry == nil { if phase == .off { phase = .missing } } else if phase == .missing { phase = .off }
        dial()
    }

    private var seeking = 0
    /// An app writes its file a moment before its socket listens, and the folder doesn't change again after
    /// that: one that was opened by hand stayed "off". So a change is followed by a few more tries.
    private func seek() {
        seeking += 1
        let mine = seeking
        for i in 1...12 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.4) { [weak self] in
                guard let self, mine == self.seeking, self.phase == .off else { return }
                self.dial()
            }
        }
    }

    // ------------------------------------------------------------------ the line
    private func dial() {
        guard line == nil, let entry, FileManager.default.fileExists(atPath: entry.socket) else { return }
        let c = NWConnection(to: .unix(path: entry.socket), using: .tcp)
        line = c; open = false; rest = Data()
        c.stateUpdateHandler = { [weak self, weak c] s in
            guard let self, let c, self.line === c else { return }
            switch s {
            case .ready: self.open = true; self.read(c); self.send("hello")
            case .waiting, .failed: self.drop(c)      // waiting: a socket that nobody listens on
            default: break
            }
        }
        c.start(queue: .main)
    }

    private func read(_ c: NWConnection) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 1 << 16) { [weak self, weak c] data, _, done, error in
            guard let self, let c, self.line === c else { return }
            if let data { self.take(data) }
            if done || error != nil { self.drop(c) } else { self.read(c) }
        }
    }

    private func take(_ d: Data) {
        rest.append(d)
        while let i = rest.firstIndex(of: 10) {
            let one = Data(rest[..<i])
            rest = Data(rest[(i + 1)...])
            guard let m = (try? JSONSerialization.jsonObject(with: one)) as? [String: Any] else { continue }
            if let n = m["pid"] as? Int { pid = pid_t(n) }
            onMessage?(m)
            if phase != .stopping { alarm?.cancel(); alarm = nil; phase = .on }
        }
        if rest.count > 1 << 20 { rest = Data() }
    }

    private func drop(_ c: NWConnection) {
        c.stateUpdateHandler = nil; c.cancel(); line = nil
        guard open else { return }                    // it was never there; a start goes on trying
        open = false
        switch phase {
        case .stopping: settle()
        case .starting: break
        // the process may be heard of first, and it knows more
        case .failed(.ended): alarm?.cancel(); alarm = nil
        default: alarm?.cancel(); alarm = nil; phase = entry == nil ? .missing : .off
        }
    }

    private func ring(in seconds: Double, _ then: @escaping (RemoteApp) -> Void) {
        alarm?.cancel()
        let w = DispatchWorkItem { [weak self] in guard let self else { return }; self.alarm = nil; then(self) }
        alarm = w
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: w)
    }

    // ------------------------------------------------------------------ what the island asks
    func send(_ what: String, _ value: Any? = nil, name: String? = nil) {
        guard open, let line else { return }
        var m: [String: Any] = ["do": what]
        m["value"] = value; m["name"] = name
        guard var d = try? JSONSerialization.data(withJSONObject: m) else { return }
        d.append(10)
        line.send(content: d, completion: .contentProcessed { _ in })
        // a second command while the first waits doesn't give it more time
        if alarm == nil { ring(in: patience) { $0.phase = .failed(.silent) } }
    }

    func start() {
        look()                                        // it may be there by now
        guard let entry, !open, phase != .starting, phase != .stopping else { return }
        if process?.isRunning != true {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: entry.run[0])
            p.arguments = Array(entry.run.dropFirst())
            if let d = entry.cwd { p.currentDirectoryURL = URL(fileURLWithPath: d) }
            // started by launchd, Guardia knows nothing of Homebrew
            var env = ProcessInfo.processInfo.environment
            env["PATH"] = ["/opt/homebrew/bin", "/usr/local/bin", env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"].joined(separator: ":")
            p.environment = env
            try? FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: log.path, contents: nil)
            let out = FileHandle(forWritingAtPath: log.path) ?? .nullDevice
            p.standardOutput = out; p.standardError = out; p.standardInput = FileHandle.nullDevice
            p.terminationHandler = { [weak self] p in DispatchQueue.main.async { self?.ended(p) } }
            do { try p.run() } catch { phase = .failed(.gone); return }
            process = p
        }
        phase = .starting
        ring(in: warmUp) { $0.phase = .failed(.late) }
        knock()
    }

    /// Its page is opened. What has failed waits for a press.
    func wake() { if phase == .off { start() } }

    /// While it starts. Its file tells when it is ready, unless that was the same all along.
    private func knock() {
        guard phase == .starting else { return }
        dial()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.knock() }
    }

    private func ended(_ p: Process) {
        guard process === p else { return }           // it was told to, see settle
        process = nil
        let well = p.terminationReason == .exit && p.terminationStatus == 0
        if well, entry?.detached == true { return }
        if phase == .starting {
            alarm?.cancel(); alarm = nil
            phase = .failed(well ? .elsewhere : .ended)
        } else if !well, phase != .stopping {
            phase = .failed(.ended)
        }
    }

    /// It is asked first. One that hangs can't hear that.
    func stop() {
        guard phase != .stopping else { return }
        guard open || process?.isRunning == true else { phase = entry == nil ? .missing : .off; return }
        if pid == 0, let process { pid = process.processIdentifier }
        alarm?.cancel(); alarm = nil
        phase = .stopping
        if open { send("quit") } else { kill(pid, SIGTERM); settle() }
        ring(in: grace) { me in
            guard me.pid > 0 else { me.phase = .failed(.silent); return }
            kill(me.pid, SIGTERM)
            me.ring(in: 2) { me in if me.phase == .stopping, me.pid > 0 { kill(me.pid, SIGKILL) } }
        }
    }

    /// The line is gone before the process is, and a new one would find the old one still there.
    private func settle(_ left: Int = 100) {
        if pid > 0, left > 0, kill(pid, 0) == 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.settle(left - 1) }
            return
        }
        alarm?.cancel(); alarm = nil
        process = nil; pid = 0
        guard again else { phase = entry == nil ? .missing : .off; return }
        // macOS needs a moment to notice that an app is gone, or `open` finds the old one
        again = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self else { return }
            self.phase = self.entry == nil ? .missing : .off
            self.start()
        }
    }

    /// Off and on again: after a permission was given, or when it hangs.
    func restart() {
        guard open || process?.isRunning == true else { start(); return }
        again = true
        stop()
    }
}
