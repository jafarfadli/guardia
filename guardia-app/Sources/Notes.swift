import Foundation

// The notes chalked on the board in the room. Written in the island (Catatan) and kept as plain
// text in ~/.guardia/notes.txt: a line per point; "- " makes a bullet, "x " one that is done,
// "# " a heading, and {kuning tebal}…{/} a colour, size or way of writing (NoteStyle). Saved a
// moment after typing stops. When the page is emptied, what was on it is kept next to it in
// notes-sebelumnya.txt.
final class Notes {
    static let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".guardia/notes.txt")
    private let file: URL
    /// What was on the page before it was emptied.
    var previous: URL { file.deletingLastPathComponent().appendingPathComponent("notes-sebelumnya.txt") }
    private(set) var text: String
    var onChange: ((String) -> Void)?
    private var saveWork: DispatchWorkItem?

    init(file: URL = Notes.url) {
        self.file = file
        text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
    }

    func set(_ t: String) {
        guard t != text else { return }
        text = t
        onChange?(t)
        saveWork?.cancel()
        let work = DispatchWorkItem { [self] in write(t) }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    /// Write now (closing the editor, quitting).
    func flush() {
        guard let w = saveWork else { return }
        w.cancel(); saveWork = nil
        write(text)
    }

    private func write(_ t: String) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let blank = { (s: String) in s.allSatisfy(\.isWhitespace) }
        if blank(t), let old = try? String(contentsOf: file, encoding: .utf8), !blank(old) {
            try? old.write(to: previous, atomically: true, encoding: .utf8)
        }
        try? t.write(to: file, atomically: true, encoding: .utf8)
    }
}
