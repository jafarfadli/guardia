import Foundation

// Laci: a drawer in the island for files on their way somewhere. Drop files on the island, go to
// another desktop (the island is on every Space), and drag them out of Laci there; a file taken
// out leaves the drawer. Only where the files are is kept (a bookmark each, so a file moved or
// renamed meanwhile is still found), in ~/.guardia/laci.json; nothing is copied.
final class Shelf {
    private struct Item: Codable { var bookmark: Data; var path: String }

    var onChange: (() -> Void)?
    private var items: [Item] = []
    private let file: URL

    init(file: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".guardia/laci.json")) {
        self.file = file
        if let d = try? Data(contentsOf: file), let list = try? JSONDecoder().decode([Item].self, from: d) { items = list }
    }

    /// The files in the drawer, oldest first; ones that are gone meanwhile drop out.
    var urls: [URL] {
        var found: [URL] = [], kept: [Item] = []
        for it in items {
            var stale = false
            guard let url = try? URL(resolvingBookmarkData: it.bookmark, options: [.withoutUI], bookmarkDataIsStale: &stale),
                  FileManager.default.fileExists(atPath: url.path) else { continue }
            found.append(url)
            kept.append(stale ? Item(bookmark: (try? url.bookmarkData()) ?? it.bookmark, path: url.path) : Item(bookmark: it.bookmark, path: url.path))
        }
        if kept.map(\.path) != items.map(\.path) { items = kept; save() }
        return found
    }

    var count: Int { urls.count }

    /// Puts files in (one already there stays once). How many went in.
    @discardableResult
    func add(_ new: [URL]) -> Int {
        let have = Set(urls.map(\.standardizedFileURL.path))
        var added = 0
        for url in new where !have.contains(url.standardizedFileURL.path) {
            guard let b = try? url.bookmarkData() else { continue }
            items.append(Item(bookmark: b, path: url.path))
            added += 1
        }
        if added > 0 { changed() }
        return added
    }

    func remove(_ gone: [URL]) {
        _ = urls // paths brought up to date for files moved meanwhile
        let paths = Set(gone.map(\.standardizedFileURL.path))
        let before = items.count
        items.removeAll { paths.contains(URL(fileURLWithPath: $0.path).standardizedFileURL.path) }
        if items.count != before { changed() }
    }

    func clear() { guard !items.isEmpty else { return }; items = []; changed() }

    private func changed() { save(); onChange?() }

    private func save() {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(items).write(to: file, options: .atomic)
    }
}
