import AppKit

// The apps on this Mac, with the other names they go by ("Word" is also "Microsoft Word").
final class AppList {
    struct App { let name: String; let url: URL; let names: [Match.Bytes] }
    private(set) var apps: [App] = []
    static let folders = ["/Applications", "/Applications/Utilities", "/System/Applications", "/System/Applications/Utilities", NSHomeDirectory() + "/Applications"]
    private let queue = DispatchQueue(label: "id.guardia.apps", qos: .utility)

    init(_ apps: [App] = []) { self.apps = apps }

    func reload(done: (() -> Void)? = nil) {
        queue.async { [weak self] in
            let list = AppList.read()
            DispatchQueue.main.async { self?.apps = list; done?() }
        }
    }

    private static let makers = ["Microsoft", "Google", "Adobe"]
    static func app(_ url: URL, names: [String]) -> App {
        var seen = Set<String>(), all: [Match.Bytes] = []
        // "Microsoft Word" is Word to everybody
        let short = names.compactMap { n in makers.first { n.hasPrefix($0 + " ") }.map { String(n.dropFirst($0.count + 1)) } }
        for n in names + short where seen.insert(Match.fold(n)).inserted { all.append(Match.bytes(n)) }
        return App(name: names[0], url: url, names: all)
    }

    private static func read() -> [App] {
        let fm = FileManager.default
        var out: [App] = [], seen = Set<String>()
        func add(_ url: URL) {
            guard seen.insert(url.resolvingSymlinksInPath().path).inserted else { return }
            let file = url.deletingPathExtension().lastPathComponent
            let info = NSDictionary(contentsOf: url.appendingPathComponent("Contents/Info.plist"))
            // helpers without a window of their own are nothing to open
            if info?["LSBackgroundOnly"] as? Bool == true { return }
            var shown = fm.displayName(atPath: url.path)
            if shown.hasSuffix(".app") { shown.removeLast(4) }
            out.append(app(url, names: [shown, file, info?["CFBundleDisplayName"] as? String, info?["CFBundleName"] as? String].compactMap { $0 }.filter { !$0.isEmpty }))
        }
        for dir in folders {
            for name in (try? fm.contentsOfDirectory(atPath: dir)) ?? [] where !name.hasPrefix(".") {
                let url = URL(fileURLWithPath: dir + "/" + name)
                if name.hasSuffix(".app") { add(url); continue }
                // one folder deep: /Applications/Adobe …/Photoshop.app
                guard dir == "/Applications", name != "Utilities", let inside = try? fm.contentsOfDirectory(atPath: url.path) else { continue }
                for n in inside where n.hasSuffix(".app") { add(url.appendingPathComponent(n)) }
            }
        }
        add(URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"))
        return out
    }

    func find(_ words: [Match.Bytes]) -> [(app: App, score: Double)] {
        apps.compactMap { a in
            a.names.compactMap { n in n.withUnsafeBufferPointer { Match.score(words, name: $0, loose: true) } }.max().map { (a, $0) }
        }
    }
}
