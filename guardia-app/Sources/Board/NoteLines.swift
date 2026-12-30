import Foundation

// The lines of a note. In the file it starts with "# its title"; then "- " is a point,
// "x " one that is done, "# " a heading, anything else just words. While it is being written a
// point shows a box instead of its dash: "☐⇥" and "☑⇥" in the text view stand for "- " and "x ".
enum NoteLines {
    enum Kind { case title, todo, done, heading, plain }
    struct Line: Equatable {
        let kind: Kind
        /// With its codes ({kuning}…); `words` is without them.
        let text: String
        var words: String { NoteLines.plain(text).trimmingCharacters(in: .whitespaces) }
    }
    static let open = "☐\t", ticked = "☑\t"

    static func lines(_ text: String) -> [String] { text.components(separatedBy: "\n") }

    private static func cut(_ s: String, _ pattern: String) -> String? {
        s.range(of: pattern, options: .regularExpression).map { String(s[$0.upperBound...]) }
    }

    static func line(_ s: String) -> Line {
        if let r = cut(s, "^\\s*(?:\\[[xX]\\]|[xX✓☑])(?:\\s+|$)") { return Line(kind: .done, text: r) }
        if let r = cut(s, "^\\s*(?:\\[ ?\\]|[-•*·☐])(?:\\s+|$)") { return Line(kind: .todo, text: r) }
        if let r = cut(s, "^\\s*#+\\s*") { return Line(kind: .heading, text: r) }
        return Line(kind: .plain, text: s)
    }

    /// Every line; the first is the title, whatever it starts with, unless `title` says this is
    /// only a piece of a note (something copied or pasted).
    static func parse(_ text: String, title: Bool = true) -> [Line] {
        lines(text).enumerated().map { i, s in
            i == 0 && title ? Line(kind: .title, text: cut(s, "^\\s*#+\\s*") ?? s) : line(s)
        }
    }

    private static let codes = try! NSRegularExpression(pattern: "\\{(?:/|(?:(?:putih|kuning|pink|biru|hijau|besar|kecil|tebal|garis|lingkar|kotak|coret|cetak) ?)+)\\}", options: .caseInsensitive)
    /// Without the codes of the pens.
    static func plain(_ s: String) -> String { codes.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "") }

    /// The text with the point on `line` ticked, or no longer.
    static func ticked(_ text: String, line n: Int) -> String {
        var all = lines(text)
        guard n > 0, n < all.count else { return text }
        let l = line(all[n])
        switch l.kind {
        case .todo: all[n] = "x " + l.text
        case .done: all[n] = "- " + l.text
        default: return text
        }
        return all.joined(separator: "\n")
    }

    // ------------------------------------------------------------------ in the text view
    static func shown(_ text: String, title: Bool = true) -> String {
        zip(lines(text), parse(text, title: title)).map { raw, l in
            switch l.kind {
            case .title: return l.text
            case .todo: return open + l.text
            case .done: return ticked + l.text
            case .heading, .plain: return raw
            }
        }.joined(separator: "\n")
    }

    static func stored(_ shown: String, title: Bool = true) -> String {
        lines(shown).enumerated().map { i, s in
            if i == 0 && title { return "# " + (s.hasPrefix(open) || s.hasPrefix(ticked) ? String(s.dropFirst(2)) : s) }
            if s.hasPrefix(open) { return "- " + s.dropFirst(2) }
            if s.hasPrefix(ticked) { return "x " + s.dropFirst(2) }
            // the box is left when only its tab was taken away
            if s.hasPrefix("☐") || s.hasPrefix("☑") { return String(s.dropFirst()) }
            return s
        }.joined(separator: "\n")
    }

    /// Return, with the caret in `line` (as shown): what goes in, and whether the line's own box goes.
    static func onReturn(_ line: String, first: Bool) -> (insert: String, unbox: Bool) {
        if first { return ("\n" + open, false) }
        guard line.hasPrefix(open) || line.hasPrefix(ticked) else { return ("\n", false) }
        // Return on an empty point: enough points
        return line.dropFirst(2).allSatisfy(\.isWhitespace) ? ("", true) : ("\n" + open, false)
    }

    /// A line that was just made into a point by typing "- " at its beginning ("x " for a done one).
    static func boxed(_ line: String) -> String? {
        if line == "- " || line == "* " { return open }
        return line == "x " || line == "X " ? ticked : nil
    }
}
