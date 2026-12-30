import AppKit
import Darwin

// Where the wall gets what it shows: GitHub, how hard the Mac works, the internet; and what Claude
// Code is doing, for the cats. The load and the internet are looked at only while the desktop can
// be seen (AppDelegate starts and stops them).

// ------------------------------------------------------------------ Claude Code sessions
// Claude Code keeps a record per running session in ~/.claude/sessions/<pid>.json: its name, a
// status ("busy" while it works) and, while Remote Control is on, a bridgeSessionId. This is
// Claude Code's own bookkeeping, not a promised format: when a field is missing the session is
// simply left out. The cats watch them all, and hear when one that worked a while hands the
// turn back.
final class ClaudeSessions {
    struct Session: Equatable { let name: String; let running: Bool }
    struct Record: Equatable { let pid: Int32; let name: String; let busy: Bool; let remote: Bool }
    var onChange: (([Session]) -> Void)?
    /// Whether any session works now; and a name when one stops after working half a minute or more.
    var onWork: ((_ busy: Bool, _ done: String?) -> Void)?
    private var timer: Timer?
    private var last: [Session]?
    private var busySince: [Int32: Date] = [:]
    private var wasBusy = false
    private let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/sessions")

    func start() {
        scan()
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in self?.scan() }
        timer?.tolerance = 0.5
    }

    private func scan() {
        let dir = self.dir
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let records = ClaudeSessions.read(dir)
            DispatchQueue.main.async {
                guard let self else { return }
                let list = records.filter(\.remote).map { Session(name: $0.name, running: $0.busy) }
                if list != self.last { self.last = list; self.onChange?(list) }
                self.follow(records)
            }
        }
    }

    private func follow(_ records: [Record]) {
        var done: String?
        for r in records {
            if r.busy { if busySince[r.pid] == nil { busySince[r.pid] = Date() } }
            else if let since = busySince.removeValue(forKey: r.pid), Date().timeIntervalSince(since) >= 30 { done = r.name }
        }
        // a session that quit while busy is just gone
        let alive = Set(records.map(\.pid))
        busySince = busySince.filter { alive.contains($0.key) }
        let busy = !busySince.isEmpty
        if busy != wasBusy || done != nil { wasBusy = busy; onWork?(busy, done) }
    }

    static func read(_ dir: URL) -> [Record] {
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        var out: [Record] = []
        for f in files where f.pathExtension == "json" {
            guard let d = try? Data(contentsOf: f), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  let pid = (j["pid"] as? NSNumber)?.int32Value, alive(pid) else { continue }
            let cwd = (j["cwd"] as? String).map { URL(fileURLWithPath: $0).lastPathComponent } ?? "claude"
            let name = (j["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? cwd
            let remote = !((j["bridgeSessionId"] as? String) ?? "").isEmpty
            out.append(Record(pid: pid, name: name, busy: (j["status"] as? String) == "busy", remote: remote))
        }
        return out.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private static func alive(_ pid: Int32) -> Bool { kill(pid, 0) == 0 || errno == EPERM }
}

// ------------------------------------------------------------------ GitHub
// The last seventeen weeks of the contribution calendar of the account `gh` is logged in to, with
// GitHub's own levels (0 none … 4 most), and for how many days in a row something was done. Private
// repositories count only when "Include private contributions on my profile" is on in GitHub's
// settings. The last answer is kept, so the sheet isn't empty without internet.
final class GitHubStreak {
    static let weeks = 17
    var onChange: ((RoomPicture.GitHub) -> Void)?
    private var timer: Timer?
    static let gh = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"].first { FileManager.default.isExecutableFile(atPath: $0) }
    struct Day: Codable { let date: String, level: Int, count: Int }
    private static let kept = "github"

    func start() {
        if let d = UserDefaults.standard.data(forKey: GitHubStreak.kept), let days = try? JSONDecoder().decode([[Day]].self, from: d) { onChange?(GitHubStreak.card(days)) }
        fetch()
        timer = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: true) { [weak self] _ in self?.fetch() }
        timer?.tolerance = 60
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { self?.fetch() }
        }
    }

    func fetch() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let days = GitHubStreak.load() else { return }
            DispatchQueue.main.async {
                UserDefaults.standard.set(try? JSONEncoder().encode(days), forKey: GitHubStreak.kept)
                self?.onChange?(GitHubStreak.card(days))
            }
        }
    }

    private static let query = "query{viewer{contributionsCollection{contributionCalendar{weeks{contributionDays{date contributionCount contributionLevel}}}}}}"
    private static let levels = ["NONE": 0, "FIRST_QUARTILE": 1, "SECOND_QUARTILE": 2, "THIRD_QUARTILE": 3, "FOURTH_QUARTILE": 4]

    /// Every week of the past year, Sunday to Saturday; the last one stops at today.
    static func load() -> [[Day]]? {
        guard let gh else { return nil }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: gh)
        p.arguments = ["api", "graphql", "-f", "query=\(query)"]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0,
              let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let weeks = ((((j["data"] as? [String: Any])?["viewer"] as? [String: Any])?["contributionsCollection"] as? [String: Any])?["contributionCalendar"] as? [String: Any])?["weeks"] as? [[String: Any]]
        else { return nil }
        return weeks.map { w in
            ((w["contributionDays"] as? [[String: Any]]) ?? []).map { Day(date: $0["date"] as? String ?? "", level: levels[$0["contributionLevel"] as? String ?? ""] ?? 0, count: $0["contributionCount"] as? Int ?? 0) }
        }
    }

    private static let names = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"]
    static func card(_ all: [[Day]]) -> RoomPicture.GitHub {
        let recent = Array(all.suffix(weeks))
        // a month is named at its first whole week, when there is room for the word
        var months = recent.map { _ in "" }, last = -9, was = ""
        for (i, w) in recent.enumerated() {
            let m = String((w.first?.date ?? "").dropFirst(5).prefix(2))
            if m != was, i - last >= 3, i < recent.count - 1, let n = Int(m), (1...12).contains(n) { months[i] = names[n - 1]; last = i }
            was = m
        }
        // today still counts as part of the row while nothing is done yet
        var days = all.flatMap { $0 }
        if days.last?.count == 0 { days.removeLast() }
        return .init(weeks: recent.map { w in w.map(\.level) + Array(repeating: -1, count: max(0, 7 - w.count)) }, months: months, streak: days.reversed().prefix { $0.count > 0 }.count)
    }
}

// ------------------------------------------------------------------ how hard the Mac works
// The processor over the last seconds; the memory in use as Activity Monitor counts it; and how
// short of memory macOS says it is, which is what the RAM needle shows (a Mac fills its memory
// whatever you do, so the number alone would always look alarming).
final class SystemLoad {
    var onChange: ((RoomPicture.Load) -> Void)?
    /// It runs hot: the cats notice.
    var onHot: ((Bool) -> Void)?
    private var timer: Timer?
    private var prev: host_cpu_load_info?
    private var busy = 0.0, hot = false
    private(set) var last = RoomPicture.Load()

    func start() {
        guard timer == nil else { return }
        prev = SystemLoad.ticks()
        // a first look soon, then every five seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in if self?.timer != nil { self?.sample() } }
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.sample() }
        timer?.tolerance = 1
    }
    func stop() { timer?.invalidate(); timer = nil }

    private func sample() {
        if let now = SystemLoad.ticks(), let p = prev {
            let d = { (a: UInt32, b: UInt32) in Double(a &- b) }
            let work = d(now.cpu_ticks.0, p.cpu_ticks.0) + d(now.cpu_ticks.1, p.cpu_ticks.1) + d(now.cpu_ticks.3, p.cpu_ticks.3)
            let total = work + d(now.cpu_ticks.2, p.cpu_ticks.2)
            if total > 0 { last.cpu = work / total; busy = busy * 0.8 + last.cpu * 0.2 }
            prev = now
        }
        last.ram = SystemLoad.used()
        last.pressure = SystemLoad.pressure()
        onChange?(last)
        let thermal = ProcessInfo.processInfo.thermalState, h = busy > 0.85 || last.pressure >= 0.88 || thermal == .serious || thermal == .critical
        if h != hot { hot = h; onHot?(h) }
    }

    /// The part of memory macOS can't hand out at once, held inside the colour of the dial that
    /// its own word (normal, warning, critical) belongs to.
    static func pressure() -> Double {
        func read(_ name: String) -> Int { var v: Int32 = 0, n = MemoryLayout<Int32>.size; return sysctlbyname(name, &v, &n, nil, 0) == 0 ? Int(v) : 0 }
        let full = 1 - Double(read("kern.memorystatus_level")) / 100
        switch read("kern.memorystatus_vm_pressure_level") {
        case 4...: return max(0.88, full)
        case 2...3: return min(0.84, max(0.63, full))
        default: return min(0.58, full)
        }
    }

    /// GB: the memory of apps, what the system holds on to, and what is compressed.
    static func used() -> Double {
        var v = vm_statistics64()
        var n = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let ok = withUnsafeMutablePointer(to: &v) { p in p.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics64(host, HOST_VM_INFO64, $0, &n) } }
        guard ok == KERN_SUCCESS else { return 0 }
        let pages = Double(v.internal_page_count) - Double(v.purgeable_count) + Double(v.wire_count) + Double(v.compressor_page_count)
        return pages * Double(sysconf(_SC_PAGESIZE)) / 1_073_741_824
    }

    private static let host = mach_host_self()
    private static func ticks() -> host_cpu_load_info? {
        var info = host_cpu_load_info()
        var n = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &info) { p in p.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &n) } }
        return r == KERN_SUCCESS ? info : nil
    }
}

// ------------------------------------------------------------------ the internet
// An echo to 1.1.1.1 every five seconds, two seconds at most; the last twenty answers in ms, nil
// for none. One lost answer is nothing, two in a row and the line is down. macOS lets any program
// send these (an ICMP socket of the datagram kind), so nothing has to be started for it.
final class NetPing {
    static let host = "1.1.1.1", slow = 100.0
    var onChange: ((RoomPicture.Ping) -> Void)?
    private var history: [Double?] = []
    private var timer: Timer?, stopped = Date.distantPast, busy = false
    private let queue = DispatchQueue(label: "id.guardia.ping", qos: .utility)

    func start() {
        guard timer == nil else { return }
        // answers from before the desktop was covered for long say nothing about now
        if Date().timeIntervalSince(stopped) > 60 { history = [] }
        probe()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.probe() }
        timer?.tolerance = 0.5
    }
    func stop() { guard timer != nil else { return }; timer?.invalidate(); timer = nil; stopped = Date() }

    private func probe() {
        guard !busy else { return }
        busy = true
        queue.async { [weak self] in
            let ms = NetPing.ping()
            DispatchQueue.main.async { guard let self else { return }; self.busy = false; self.add(ms) }
        }
    }

    private func add(_ ms: Double?) {
        history.append(ms)
        if history.count > 20 { history.removeFirst(history.count - 20) }
        onChange?(.init(history: history, line: NetPing.line(history)))
    }

    /// What the last answers say about the line.
    static func line(_ h: [Double?]) -> RoomPicture.Line {
        let last = h.suffix(3).compactMap { $0 }.sorted()
        if h.suffix(2).allSatisfy({ $0 == nil }) { return h.count < 2 ? .waiting : .down }
        return last[last.count / 2] > slow ? .slow : .fast
    }

    private nonisolated(unsafe) static var count: UInt16 = 0
    static func ping(timeout: Int = 2) -> Double? {
        let s = socket(AF_INET, SOCK_DGRAM, IPPROTO_ICMP)
        guard s >= 0 else { return nil }
        defer { close(s) }
        var wait = timeval(tv_sec: timeout, tv_usec: 0)
        setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &wait, socklen_t(MemoryLayout<timeval>.size))
        var to = sockaddr_in()
        to.sin_family = sa_family_t(AF_INET); to.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        inet_pton(AF_INET, host, &to.sin_addr)
        count &+= 1
        let id = UInt16(truncatingIfNeeded: getpid()), seq = count
        // type 8, code 0, sum, id, number, and eight bytes of nothing
        var p: [UInt8] = [8, 0, 0, 0, UInt8(id >> 8), UInt8(id & 255), UInt8(seq >> 8), UInt8(seq & 255)] + [UInt8](repeating: 0x47, count: 8)
        var sum = stride(from: 0, to: p.count, by: 2).reduce(UInt32(0)) { $0 + UInt32(p[$1]) << 8 + UInt32(p[$1 + 1]) }
        while sum >> 16 != 0 { sum = sum & 0xFFFF + sum >> 16 }
        p[2] = UInt8(~sum >> 8 & 255); p[3] = UInt8(~sum & 255)
        let t0 = DispatchTime.now().uptimeNanoseconds, ms = { Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6 }
        let sent = withUnsafePointer(to: &to) { a in a.withMemoryRebound(to: sockaddr.self, capacity: 1) { sendto(s, p, p.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        guard sent == p.count else { return nil }
        var buf = [UInt8](repeating: 0, count: 256)
        while ms() < Double(timeout) * 1000 {
            let n = recv(s, &buf, buf.count, 0)
            guard n > 0 else { return nil }
            // the answer comes with its IP header in front
            let h = Int(buf[0] & 15) * 4
            if n >= h + 8, buf[h] == 0, buf[h + 6] == p[6], buf[h + 7] == p[7] { return ms() }
        }
        return nil
    }
}
