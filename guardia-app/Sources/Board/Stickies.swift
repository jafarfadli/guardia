import Foundation

// The notes on the board: one text file per sticky in ~/.guardia/notes, and board.json with their
// order and colours. The first line of a sticky is its title; a short one is only that.
// Nothing written here is ever thrown away for good: a removed sticky moves to notes/dibuang, and
// if board.json is damaged the text files are enough to build it again.
final class Stickies {
    struct Sticky: Equatable {
        let id: String
        var colour: String
        var text: String
        var blank: Bool { NoteLines.parse(text).allSatisfy(\.words.isEmpty) }
        /// Its title, or the first words on it.
        var name: String {
            let first = NoteLines.parse(text).first { !$0.words.isEmpty }?.words ?? ""
            return first.isEmpty ? "Tanpa judul" : first
        }
    }
    static let colours = ["kuning", "biru", "hijau", "pink", "krem"]
    static let home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".guardia/notes")
    /// Where the notes were before there were stickies; read once, never written.
    static let old = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".guardia/notes.txt")
    private static let kept = 50
    /// As many as can be read at a glance. Older boards may hold more; those stay.
    static let limit = 6
    var full: Bool { all.count >= Stickies.limit }

    let dir: URL
    private(set) var all: [Sticky] = []
    /// Something changed: what is on the board, in which order, or in which colour (or only words).
    var onChange: ((_ onlyWords: Bool) -> Void)?
    private var next = 1
    private var dirty: Set<String> = []
    private var saveWork: DispatchWorkItem?
    private var removed: (sticky: Sticky, index: Int)?

    subscript(id: String) -> Sticky? { all.first { $0.id == id } }

    private var board: URL { dir.appendingPathComponent("board.json") }
    private var bin: URL { dir.appendingPathComponent("dibuang") }
    private func file(_ id: String) -> URL { dir.appendingPathComponent(id + ".txt") }

    private struct Saved: Codable {
        struct Item: Codable { var id: String, colour: String }
        var next: Int, stickies: [Item]
    }

    init(dir: URL = Stickies.home, old: URL? = Stickies.old) {
        self.dir = dir
        let fm = FileManager.default, first = !fm.fileExists(atPath: dir.path)
        let texts = Stickies.texts(in: dir), saved = (try? Data(contentsOf: board)).flatMap { try? JSONDecoder().decode(Saved.self, from: $0) }
        for i in saved?.stickies ?? [] {
            guard let t = texts[i.id], self[i.id] == nil else { continue }
            all.append(Sticky(id: i.id, colour: Stickies.colours.contains(i.colour) ? i.colour : "krem", text: t))
        }
        // files the list doesn't know: written by hand, or the list was lost
        let numbers = { (names: [String]) in names.compactMap { Int($0) }.max() ?? 0 }
        for (id, t) in texts.sorted(by: { $0.key.localizedStandardCompare($1.key) == .orderedAscending }) where self[id] == nil {
            all.append(Sticky(id: id, colour: Stickies.colours[all.count % Stickies.colours.count], text: t))
        }
        next = max(saved?.next ?? 1, numbers(Array(texts.keys)) + 1, numbers(Array(Stickies.texts(in: bin).keys)) + 1)
        if first, let old, let t = try? String(contentsOf: old, encoding: .utf8), !t.allSatisfy(\.isWhitespace) {
            add(t.hasPrefix("#") ? t : "# Catatan\n" + t)
        }
    }

    private static func texts(in dir: URL) -> [String: String] {
        var out: [String: String] = [:]
        for f in (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [] where f.pathExtension == "txt" {
            if let t = try? String(contentsOf: f, encoding: .utf8) { out[f.deletingPathExtension().lastPathComponent] = t }
        }
        return out
    }

    // ------------------------------------------------------------------ changing it
    /// A new one goes last, so the others stay where they are.
    @discardableResult
    func add(_ text: String = "", colour: String? = nil) -> Sticky {
        // the colour used least so far, in their order
        let turn = Stickies.colours, pick = turn.min { a, b in
            let n = { (c: String) in self.all.filter { $0.colour == c }.count }
            return n(a) != n(b) ? n(a) < n(b) : turn.firstIndex(of: a)! < turn.firstIndex(of: b)!
        }
        let s = Sticky(id: "\(next)", colour: colour ?? pick ?? "krem", text: text)
        next += 1
        all.append(s)
        dirty.insert(s.id)
        flush()
        onChange?(false)
        return s
    }

    func set(_ id: String, text: String) {
        guard let i = all.firstIndex(where: { $0.id == id }), all[i].text != text else { return }
        all[i].text = text
        dirty.insert(id)
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.flush() }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
        onChange?(true)
    }

    func set(_ id: String, colour: String) {
        guard let i = all.firstIndex(where: { $0.id == id }), all[i].colour != colour, Stickies.colours.contains(colour) else { return }
        all[i].colour = colour
        saveBoard()
        onChange?(false)
    }

    /// Ticks a point, or takes the tick off: `line` counts the lines of its text.
    func tick(_ id: String, line: Int) {
        guard let s = self[id] else { return }
        set(id, text: NoteLines.ticked(s.text, line: line))
    }

    /// Puts it at `index` among the others.
    func move(_ id: String, to index: Int) {
        guard let from = all.firstIndex(where: { $0.id == id }) else { return }
        let to = min(max(0, index), all.count - 1)
        guard to != from else { return }
        all.insert(all.remove(at: from), at: to)
        saveBoard()
        onChange?(false)
    }

    /// Off the board, into notes/dibuang. An empty one just goes.
    func remove(_ id: String) {
        guard let i = all.firstIndex(where: { $0.id == id }) else { return }
        flush()
        let s = all.remove(at: i), fm = FileManager.default
        if s.blank { try? fm.removeItem(at: file(id)) } else {
            removed = (s, i)
            try? fm.createDirectory(at: bin, withIntermediateDirectories: true)
            let to = bin.appendingPathComponent(id + ".txt")
            if (try? fm.moveItem(at: file(id), to: to)) == nil {
                // never without a copy: the words are written there first
                if (try? s.text.write(to: to, atomically: true, encoding: .utf8)) != nil { try? fm.removeItem(at: file(id)) }
            }
            tidyBin()
        }
        saveBoard()
        onChange?(false)
    }

    /// The end of writing on one. An empty sticky goes; when there was something on it before, that
    /// is what goes to the bin, so rubbing everything out by accident loses nothing.
    func close(_ id: String, was: String) {
        flush()
        guard let i = all.firstIndex(where: { $0.id == id }), all[i].blank else { return }
        let before = Sticky(id: id, colour: all[i].colour, text: was)
        if !before.blank { all[i] = before; dirty.insert(id) }
        remove(id)
    }

    var canPutBack: Sticky? { removed?.sticky }
    /// The one removed last, back where it was.
    @discardableResult
    func putBack() -> Sticky? {
        guard let (s, i) = removed else { return nil }
        removed = nil
        all.insert(s, at: min(i, all.count))
        dirty.insert(s.id)
        flush()
        try? FileManager.default.removeItem(at: bin.appendingPathComponent(s.id + ".txt"))
        onChange?(false)
        return s
    }

    private func tidyBin() {
        let fm = FileManager.default
        let age = { (u: URL) in (try? fm.attributesOfItem(atPath: u.path))?[.modificationDate] as? Date ?? .distantPast }
        let files = ((try? fm.contentsOfDirectory(at: bin, includingPropertiesForKeys: nil)) ?? []).sorted { age($0) > age($1) }
        files.dropFirst(Stickies.kept).forEach { try? fm.removeItem(at: $0) }
    }

    // ------------------------------------------------------------------ on disk
    /// Write now (the end of writing, quitting).
    func flush() {
        saveWork?.cancel(); saveWork = nil
        guard !dirty.isEmpty else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for id in dirty { if let s = self[id] { try? s.text.write(to: file(id), atomically: true, encoding: .utf8) } }
        dirty.removeAll()
        saveBoard()
    }

    private func saveBoard() {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? e.encode(Saved(next: next, stickies: all.map { .init(id: $0.id, colour: $0.colour) })) { try? d.write(to: board, options: .atomic) }
    }
}
