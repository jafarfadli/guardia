import Foundation

// What was opened from the island, how often and how long ago, so that it comes first next time.
// Each opening counts one, and half of that two weeks later. Kept in ~/.guardia/usage.json.
final class Usage {
    private struct Item: Codable { var count: Double; var at: Date }
    private var items: [String: Item] = [:]
    private let file: URL
    static let halfLife: TimeInterval = 14 * 86400

    init(file: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".guardia/usage.json")) {
        self.file = file
        if let d = try? Data(contentsOf: file), let list = try? JSONDecoder().decode([String: Item].self, from: d) { items = list }
    }

    private func value(_ i: Item, _ now: Date) -> Double { i.count * pow(0.5, max(0, now.timeIntervalSince(i.at)) / Usage.halfLife) }

    /// 0 for something never opened, up to 24.
    func boost(_ id: String, now: Date = Date()) -> Double {
        guard let i = items[id] else { return 0 }
        return 24 * (1 - exp(-value(i, now) / 2.5))
    }

    /// Everything opened before with its lift, for the index.
    func boosts(prefix: String, now: Date = Date()) -> [String: Double] {
        Dictionary(uniqueKeysWithValues: items.keys.filter { $0.hasPrefix(prefix) }.map { (String($0.dropFirst(prefix.count)), boost($0, now: now)) })
    }

    func used(_ id: String, now: Date = Date()) {
        items[id] = Item(count: (items[id].map { value($0, now) } ?? 0) + 1, at: now)
        if items.count > 400 { for (k, i) in items where value(i, now) < 0.1 { items[k] = nil } }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let d = try? JSONEncoder().encode(items) { try? d.write(to: file, options: .atomic) }
    }

    /// The ones opened most, best first.
    func top(_ n: Int, now: Date = Date()) -> [String] {
        items.sorted { value($0.value, now) > value($1.value, now) }.prefix(n).map(\.key)
    }
}
