import Foundation

// The names of the files and folders in the home folder, in memory. One shard per folder, so a
// change in one folder reads that folder again and nothing else. What nobody looks for by name
// (dependencies, caches, build output, hidden files) is left out.
final class SearchIndex {
    enum Kind: UInt8 { case folder, file }
    struct Hit { let path: String; let name: String; let kind: Kind; let modified: Date; let score: Double }

    private final class Shard {
        var names: [String] = [], folded: [UInt8] = [], ends: [Int] = [], kinds: [Kind] = [], dates: [Float] = []
        var folder: [UInt8] = []     // the last two folders of the path, for "laporan ta"
        var depth = 0
        var children: [String] = []  // paths of the folders in it that were entered
    }

    private var shards: [String: Shard] = [:]
    private let lock = NSLock()
    private(set) var lastSearchMs = 0.0
    /// Folders macOS hasn't opened to Guardia yet: reading one would stop the thread until the answer.
    private var held: Set<String> = []
    func hold(_ dir: String) { lock.withLock { _ = held.insert(dir) } }
    func release(_ dir: String) { lock.withLock { _ = held.remove(dir) } }
    let home: String

    init(home: String = NSHomeDirectory()) { self.home = home }

    var count: Int { lock.withLock { shards.values.reduce(0) { $0 + $1.names.count } } }

    // ------------------------------------------------------------------ what is left out
    private static let skipped: Set<String> = ["node_modules", "bower_components", "__pycache__", "site-packages", "venv", "env", "Pods", "DerivedData",
                                               "Cache", "Caches", "CachedData", "GPUCache", "User Data", "CEF", "Icon\r", "desktop.ini"]
    private static let output: Set<String> = ["build", "dist", "out", "target", "vendor", "bin", "obj"]
    private static let project: Set<String> = ["package.json", "Cargo.toml", "pyproject.toml", "build.gradle", "CMakeLists.txt", "Package.swift", "go.mod", "Makefile", ".git"]

    /// "Chrome Apps.localized" is "Chrome Apps" in Finder.
    static func shown(_ name: String) -> String { name.hasSuffix(".localized") && name.count > 10 ? String(name.dropLast(10)) : name }

    /// Should a folder with this name be left out, next to these names?
    static func skips(_ name: String, beside: Set<String>) -> Bool {
        if name.hasPrefix(".") || name.hasPrefix("$") || skipped.contains(name) { return true }
        return output.contains(name) && !beside.isDisjoint(with: project)
    }

    /// Is this path inside something the index leaves out (an event from a cache, say)?
    func ignores(_ path: String) -> Bool {
        guard path == home || path.hasPrefix(home + "/") else { return true }
        let parts = path.dropFirst(home.count).split(separator: "/")
        // folders in ~/Music (Music, GarageBand, Audio Music Apps) and TV's library: reading one asks
        // for "Apple Music and your media library", which Guardia has no use for
        if parts.count > 1, parts[0] == "Music" || (parts[0] == "Movies" && parts[1] == "TV") { return true }
        if parts.first == "Library" || (parts.count > 1 && parts[0] == "go" && parts[1] == "pkg") { return true }
        return parts.contains { $0.hasPrefix(".") || $0.hasPrefix("$") || SearchIndex.skipped.contains(String($0)) }
    }

    // ------------------------------------------------------------------ reading folders
    private static let keys: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey, .contentModificationDateKey, .isSymbolicLinkKey]

    /// Reads one folder. Gives the folders in it that were not known yet; nil when macOS refuses to list it.
    @discardableResult
    func refresh(_ dir: String) -> [String]? {
        if lock.withLock({ held.contains(dir) }) { return [] }
        guard let shard = autoreleasepool(invoking: { read(dir) }) else { drop(dir); return nil }
        lock.lock()
        let gone = Set(shards[dir]?.children ?? []).subtracting(shard.children)
        shards[dir] = shard
        let new = shard.children.filter { shards[$0] == nil && !held.contains($0) }
        lock.unlock()
        gone.forEach(drop)
        return new
    }

    /// Reads a folder and everything below it; with `deep` off only what is new below it.
    /// False when macOS refuses to list it.
    @discardableResult
    func scan(_ path: String, deep: Bool = true) -> Bool {
        if deep { drop(path) }
        guard var stack = refresh(path) else { return false }
        while let dir = stack.popLast() { stack += refresh(dir) ?? [] }
        return true
    }

    /// Something changed in `dir`: read it again if it is part of the index.
    func changed(_ dir: String, below: Bool) {
        if below {
            // macOS lost count: start again from the nearest folder that is known
            var d = dir
            while !knows(d) { let up = (d as NSString).deletingLastPathComponent; if up.count < home.count || up == d { return }; d = up }
            if d == home { refresh(home)?.forEach { scan($0) } } else { scan(d) }
        } else if knows(dir) { scan(dir, deep: false) }
    }
    func knows(_ dir: String) -> Bool { lock.withLock { shards[dir] != nil } }

    /// One name in a folder. `enters` is a folder to go into (not a package like .app, not a link).
    struct Entry { let name: String; let enters: Bool; let modified: Double }

    private func read(_ dir: String) -> Shard? {
        guard let urls = try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: dir, isDirectory: true), includingPropertiesForKeys: Array(SearchIndex.keys)) else { return nil }
        return shard(dir, urls.compactMap { u in
            guard let v = try? u.resourceValues(forKeys: SearchIndex.keys) else { return nil }
            return Entry(name: u.lastPathComponent, enters: v.isDirectory == true && v.isPackage != true && v.isSymbolicLink != true,
                         modified: v.contentModificationDate?.timeIntervalSinceReferenceDate ?? 0)
        })
    }

    private func shard(_ dir: String, _ entries: [Entry]) -> Shard {
        let s = Shard(), beside = Set(entries.map(\.name))
        let parts = dir.dropFirst(home.count).split(separator: "/")
        s.depth = parts.count
        s.folder = Match.bytes(parts.suffix(2).joined(separator: " "))
        for e in entries {
            if e.name.hasPrefix(".") || e.name.hasPrefix("~$") || e.name.hasPrefix("$") || SearchIndex.skipped.contains(e.name) { continue }
            let path = dir + "/" + e.name
            if e.enters && (SearchIndex.skips(e.name, beside: beside) || ignores(path)) { continue }
            s.names.append(e.name)
            s.folded += Match.bytes(e.name)
            s.ends.append(s.folded.count)
            s.kinds.append(e.enters ? .folder : .file)
            s.dates.append(Float(e.modified))
            if e.enters { s.children.append(path) }
        }
        return s
    }

    /// A folder as if it had been read (the tests use it to fill an index without files).
    func put(_ dir: String, _ entries: [Entry]) { let s = shard(dir, entries); lock.withLock { shards[dir] = s } }

    private func drop(_ dir: String) {
        lock.withLock {
            let below = dir + "/"
            for k in shards.keys where k == dir || k.hasPrefix(below) { shards[k] = nil }
        }
    }

    // ------------------------------------------------------------------ searching
    /// `boosts`: what was opened before, by path, and how much that lifts it.
    func find(_ query: String, limit: Int = 12, now: Date = Date(), boosts: [String: Double] = [:]) -> [Hit] {
        let words = Match.words(query)
        guard !words.isEmpty else { return [] }
        let t0 = DispatchTime.now()
        let all = lock.withLock { shards }
        let today = now.timeIntervalSinceReferenceDate
        typealias Found = (score: Double, dir: String, i: Int, shard: Shard)
        func value(_ s: Shard, _ i: Int, _ buf: UnsafeBufferPointer<UInt8>) -> Double? {
            guard let v = Match.score(words, name: UnsafeBufferPointer(rebasing: buf[(i == 0 ? 0 : s.ends[i - 1])..<s.ends[i]]), folder: s.folder) else { return nil }
            let days = max(0, (today - Double(s.dates[i])) / 86400)
            return v + 10 * exp(-days / 30) - Double(min(s.depth, 8)) * 1.2 + (s.kinds[i] == .folder ? 3 : 0)
        }
        var best: [Found] = [], floor = -Double.infinity
        let keep = max(24, limit)
        for (dir, s) in all {
            s.folded.withUnsafeBufferPointer { buf in
                for i in 0..<s.ends.count { if let v = value(s, i, buf), v > floor { best.append((v, dir, i, s)) } }
            }
            if best.count > keep * 8 { best.sort { $0.score > $1.score }; best.removeLast(best.count - keep); floor = best.last!.score }
        }
        // what was opened before is looked at on its own: a common word must not crowd it out
        var hits: [String: Hit] = [:]
        func add(_ f: Found) {
            let path = f.dir + "/" + f.shard.names[f.i]
            hits[path] = Hit(path: path, name: SearchIndex.shown(f.shard.names[f.i]), kind: f.shard.kinds[f.i], modified: Date(timeIntervalSinceReferenceDate: Double(f.shard.dates[f.i])), score: f.score + (boosts[path] ?? 0))
        }
        best.forEach(add)
        for path in boosts.keys {
            let dir = (path as NSString).deletingLastPathComponent
            guard let s = all[dir], let i = s.names.firstIndex(of: (path as NSString).lastPathComponent) else { continue }
            if let v = s.folded.withUnsafeBufferPointer({ value(s, i, $0) }) { add((v, dir, i, s)) }
        }
        lastSearchMs = Double(DispatchTime.now().uptimeNanoseconds - t0.uptimeNanoseconds) / 1e6
        return Array(hits.values.sorted { $0.score != $1.score ? $0.score > $1.score : $0.path < $1.path }.prefix(limit))
    }
}
