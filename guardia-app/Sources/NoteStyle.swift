import AppKit

// How a note is written. In the file the pens are codes in the text: {kuning tebal}teks{/}, a colour,
// a size, a way of writing; without {/} it lasts to the end of the line, and braces with any unknown
// word in them stay text. In an editor there are no codes to see: they become an attribute of the
// letters when a note is opened and codes again when it is saved.
extension NSAttributedString.Key {
    /// The pens a letter was written with: "kuning tebal".
    static let noteTags = NSAttributedString.Key("guardia.tags")
}

enum NoteStyle {
    static let colours = ["putih", "kuning", "pink", "biru", "hijau"]      // "putih" is the plain ink
    static let sizes = ["besar", "kecil"]
    static let styles = ["tebal", "garis", "lingkar", "kotak", "coret", "cetak"]
    private static let known = Set(colours + sizes + styles)
    private static let pattern = try! NSRegularExpression(pattern: "\\{([^{}\\n]*)\\}")

    /// A line of a file in stretches, each with its pens.
    static func runs(_ line: String) -> [(text: String, tags: [String])] {
        let s = line as NSString
        var out: [(String, [String])] = [], tags: [String] = [], at = 0
        func take(to end: Int) { if end > at { out.append((s.substring(with: NSRange(location: at, length: end - at)), tags)) } }
        for m in pattern.matches(in: line, range: NSRange(location: 0, length: s.length)) {
            let inside = s.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces).lowercased()
            let words = inside.split(separator: " ").map(String.init)
            guard inside == "/" || (!words.isEmpty && words.allSatisfy(known.contains)) else { continue }
            take(to: m.range.location)
            at = NSMaxRange(m.range)
            tags = inside == "/" ? [] : words.filter { $0 != "putih" }
        }
        take(to: s.length)
        return out
    }

    /// The text of a file as an editor holds it: boxes for dashes, pens as attributes, nothing coloured yet.
    static func open(_ text: String) -> NSMutableAttributedString {
        let out = NSMutableAttributedString()
        for (i, l) in NoteLines.shown(text).components(separatedBy: "\n").enumerated() {
            if i > 0 { out.append(NSAttributedString(string: "\n")) }
            for r in runs(l) { out.append(NSAttributedString(string: r.text, attributes: r.tags.isEmpty ? [:] : [.noteTags: r.tags.joined(separator: " ")])) }
        }
        return out
    }

    /// And back to what goes in the file.
    static func save(_ s: NSAttributedString) -> String {
        let all = s.string as NSString
        var out: [String] = [], at = 0
        for l in s.string.components(separatedBy: "\n") {
            let n = (l as NSString).length, lead = body(l)
            var line = (l as NSString).substring(to: lead), last = ""
            if n > lead {
                s.enumerateAttribute(.noteTags, in: NSRange(location: at + lead, length: n - lead)) { v, r, _ in
                    let tags = v as? String ?? "", words = all.substring(with: r)
                    if tags != last { line += tags.isEmpty ? "{/}" : "{\(tags)}"; last = tags }
                    line += words
                }
            }
            out.append(line)
            at += n + 1
        }
        return NoteLines.stored(out.joined(separator: "\n"))
    }

    /// How many characters stand before the words of a line in an editor: its box, its "# ".
    static func body(_ line: String) -> Int {
        if line.hasPrefix(NoteLines.open) || line.hasPrefix(NoteLines.ticked) { return 2 }
        if line.hasPrefix("☐") || line.hasPrefix("☑") { return 1 }
        return (line as NSString).range(of: "^#+\\s*", options: .regularExpression).length
    }

    // ------------------------------------------------------------------ the pens
    static func tags(_ s: String?) -> [String] { (s ?? "").split(separator: " ").map(String.init) }

    /// With `tag` or without it; a colour or a size takes the place of the one before.
    static func with(_ tags: [String], _ tag: String, on: Bool) -> [String] {
        let group = colours.contains(tag) ? colours : sizes.contains(tag) ? sizes : [tag]
        let kept = tags.filter { !group.contains($0) }
        return on && tag != "putih" ? kept + [tag] : kept
    }

    /// The pen `tag` on the letters of `sel`, or on the whole line of a caret: taken off when all of
    /// them have it already. Returns what changed, or nil for a line without words.
    static func apply(_ tag: String, to s: NSMutableAttributedString, _ sel: NSRange, dry: Bool = false) -> NSRange? {
        let all = s.string as NSString
        var parts: [NSRange] = []
        all.enumerateSubstrings(in: all.lineRange(for: sel), options: .byLines) { line, r, _, _ in
            let lead = body(line ?? ""), words = NSRange(location: r.location + lead, length: r.length - lead)
            let part = sel.length == 0 ? words : NSIntersectionRange(words, sel)
            if part.length > 0 { parts.append(part) }
        }
        guard let first = parts.first, let last = parts.last else { return nil }
        let whole = NSRange(location: first.location, length: NSMaxRange(last) - first.location)
        if dry { return whole }
        var had = true
        for p in parts { s.enumerateAttribute(.noteTags, in: p) { v, _, _ in if !tags(v as? String).contains(tag) { had = false } } }
        for p in parts {
            var new: [(NSRange, [String])] = []
            s.enumerateAttribute(.noteTags, in: p) { v, r, _ in new.append((r, with(tags(v as? String), tag, on: !had))) }
            for (r, t) in new { if t.isEmpty { s.removeAttribute(.noteTags, range: r) } else { s.addAttribute(.noteTags, value: t.joined(separator: " "), range: r) } }
        }
        return whole
    }

    /// The pens in hand at a caret or a selection.
    static func active(_ s: NSAttributedString, _ sel: NSRange) -> [String] {
        guard s.length > 0 else { return [] }
        let all = s.string as NSString, line = all.lineRange(for: NSRange(location: min(sel.location, all.length), length: 0))
        let start = line.location + body(all.substring(with: line).trimmingCharacters(in: .newlines))
        let at = sel.length > 0 ? sel.location : max(start, sel.location - 1)
        guard at < s.length, at < NSMaxRange(line) else { return [] }
        return tags(s.attribute(.noteTags, at: at, effectiveRange: nil) as? String)
    }
}
