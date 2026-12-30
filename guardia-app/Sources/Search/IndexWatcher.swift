import Foundation
import CoreServices

// Fills the index when Guardia starts and keeps it fresh: macOS tells it which folder changed, and
// only that folder is read again. Desktop, Documents and Downloads are guarded: opening one makes
// macOS ask, and the thread that opens it waits for the answer. So each is opened first on a queue
// of its own, and the index leaves it alone until it is open.
final class IndexWatcher {
    let index: SearchIndex, apps: AppList
    /// The guarded folders macOS keeps closed to Guardia; the search says so.
    private(set) var refused: [String] = []
    /// The guarded folders whose question on the screen has no answer yet.
    private(set) var waiting: [String] = []
    private(set) var ready = false
    var onReady: (() -> Void)?
    private static let guarded = ["Desktop", "Documents", "Downloads"]
    private let queue = DispatchQueue(label: "id.guardia.index", qos: .utility)
    private var stream: FSEventStreamRef?
    private var retry: Timer?

    init(index: SearchIndex, apps: AppList) { self.index = index; self.apps = apps }

    func start() {
        guard stream == nil else { return }
        apps.reload()
        watch()
        let home = index.home
        IndexWatcher.guarded.forEach { open($0) }
        queue.async { [weak self] in
            guard let self else { return }
            self.index.scan(home)
            DispatchQueue.main.async { self.ready = true; self.onReady?() }
        }
        // allowed later in System Settings: picked up without a restart
        retry = Timer.scheduledTimer(withTimeInterval: 120, repeats: true) { [weak self] _ in self?.retryRefused() }
        retry?.tolerance = 30
    }

    private func open(_ name: String) {
        let dir = index.home + "/" + name
        index.hold(dir)
        waiting.append(name)
        DispatchQueue(label: "id.guardia.index." + name, qos: .utility).async { [weak self] in
            errno = 0
            let handle = opendir(dir), missing = errno == ENOENT
            if let handle { closedir(handle) }
            guard let self else { return }
            if handle != nil {
                self.index.release(dir)
                self.queue.async { self.index.scan(dir) }
            }
            DispatchQueue.main.async {
                self.waiting.removeAll { $0 == name }
                self.refused.removeAll { $0 == name }
                if handle == nil, !missing { self.refused.append(name); self.refused.sort() }
            }
        }
    }

    private func retryRefused() { refused.filter { !waiting.contains($0) }.forEach(open) }

    private func watch() {
        let home = index.home
        var ctx = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, count, paths, flags, _ in
            guard let info else { return }
            let me = Unmanaged<IndexWatcher>.fromOpaque(info).takeUnretainedValue()
            let list = unsafeBitCast(paths, to: NSArray.self) as? [String] ?? []
            var apps = false, dirs: [String: Bool] = [:]
            for i in 0..<min(count, list.count) {
                let p = list[i].hasSuffix("/") ? String(list[i].dropLast()) : list[i]
                if AppList.folders.contains(where: { p == $0 || p.hasPrefix($0 + "/") }) { if !p.contains(".app/Contents") { apps = true }; if p.hasPrefix("/Applications") { continue } }
                if me.index.ignores(p) { continue }
                let below = Int(flags[i]) & kFSEventStreamEventFlagMustScanSubDirs != 0
                dirs[p] = (dirs[p] ?? false) || below
            }
            for (d, below) in dirs { me.index.changed(d, below: below) }
            if apps { me.apps.reload() }
        }
        let flags = UInt32(kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagIgnoreSelf)
        guard let s = FSEventStreamCreate(nil, callback, &ctx, [home, "/Applications"] as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 1.0, flags) else { return }
        FSEventStreamSetExclusionPaths(s, ["Library", ".Trash", ".guardia", ".claude", ".cache", ".npm", "go/pkg", "Movies/CapCut/User Data"].map { home + "/" + $0 } as CFArray)
        FSEventStreamSetDispatchQueue(s, queue)
        FSEventStreamStart(s)
        stream = s
    }

    var debugState: [String: Any] { ["files": index.count, "apps": apps.apps.count, "refused": refused, "waiting": waiting, "ready": ready, "lastSearchMs": index.lastSearchMs] }
}
