import AppKit
import UniformTypeIdentifiers

// What can be done with a file, a folder or an app from the search.
enum FileActions {
    static func open(_ urls: [URL]) {
        for url in urls {
            if url.pathExtension == "app" {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            } else { NSWorkspace.shared.open(url) }
        }
    }
    static func open(_ urls: [URL], with app: URL) {
        NSWorkspace.shared.open(urls, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }
    static func reveal(_ urls: [URL]) { NSWorkspace.shared.activateFileViewerSelecting(urls) }
    static func copyPath(_ urls: [URL]) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(urls.map(\.path).joined(separator: "\n"), forType: .string)
    }

    /// The apps that open this file: the usual one first, then by name; each app once.
    static func apps(for url: URL) -> [URL] {
        let ws = NSWorkspace.shared
        let first = ws.urlForApplication(toOpen: url)
        var seen = Set<String>(), out: [URL] = []
        for a in ([first].compactMap { $0 } + ws.urlsForApplications(toOpen: url).sorted { name($0).localizedStandardCompare(name($1)) == .orderedAscending }) {
            let id = Bundle(url: a)?.bundleIdentifier ?? a.path
            if seen.insert(id).inserted, a.path.hasPrefix("/Applications") || a.path.hasPrefix("/System") || a.path.hasPrefix(NSHomeDirectory() + "/Applications") { out.append(a) }
        }
        return out
    }
    static func name(_ app: URL) -> String {
        let n = FileManager.default.displayName(atPath: app.path)
        return n.hasSuffix(".app") ? String(n.dropLast(4)) : n
    }

    /// Any app, picked in a window.
    static func chooseApp(_ then: @escaping (URL) -> Void) {
        let p = NSOpenPanel()
        p.directoryURL = URL(fileURLWithPath: "/Applications")
        p.allowedContentTypes = [.application]
        p.prompt = "Buka"
        p.message = "Buka dengan app apa?"
        NSApp.activate(ignoringOtherApps: true)
        p.begin { if $0 == .OK, let u = p.url { then(u) } }
    }

    // ------------------------------------------------------------------ icons
    private static let cache = NSCache<NSString, NSImage>()
    static func forgetIcons() { cache.removeAllObjects() }

    /// An ordinary file shows its kind (nothing is read from disk); a folder or an app its own icon.
    static func icon(_ url: URL, folder: Bool) -> NSImage {
        let own = folder || url.pathExtension == "app"
        let key = (own ? url.path : "." + url.pathExtension.lowercased()) as NSString
        if let i = cache.object(forKey: key) { return i }
        let i = own && FileManager.default.fileExists(atPath: url.path) ? NSWorkspace.shared.icon(forFile: url.path) : folder ? NSWorkspace.shared.icon(for: .folder) : NSWorkspace.shared.icon(for: UTType(filenameExtension: url.pathExtension) ?? .data)
        cache.setObject(i, forKey: key)
        return i
    }

    // ------------------------------------------------------------------ words
    /// ~/Documents/TA/x.docx → "Documents › TA"
    static func place(_ path: String) -> String {
        let dir = (path as NSString).deletingLastPathComponent, home = NSHomeDirectory()
        if dir == home { return "Folder rumah" }
        let rel = dir.hasPrefix(home + "/") ? String(dir.dropFirst(home.count + 1)) : dir
        let parts = rel.split(separator: "/").map(String.init)
        return parts.count <= 3 ? parts.joined(separator: " › ") : ([parts[0], "…"] + parts.suffix(2)).joined(separator: " › ")
    }

    private static let sameYear: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "id"); f.dateFormat = "d MMM"; return f }()
    private static let otherYear: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "id"); f.dateFormat = "d MMM yyyy"; return f }()
    static func when(_ d: Date, now: Date = Date()) -> String {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: now)).day ?? 0
        switch days {
        case ..<1: return "hari ini"
        case 1: return "kemarin"
        case 2...6: return "\(days) hari lalu"
        default: return (cal.component(.year, from: d) == cal.component(.year, from: now) ? sameYear : otherYear).string(from: d)
        }
    }
}
