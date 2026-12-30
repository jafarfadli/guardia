import AppKit

// How a note is written on the board, kept in the text itself: {kuning tebal}teks{/}. A colour of
// chalk, a size, how it is written; without {/} it lasts to the end of the line. Braces with any
// unknown word in them stay text. The board reads the same codes (wallpaper/src/widgets.js
// noteRuns). In the island the codes show small and faint, and the words around them take their
// look; the buttons above the page put them in or take them out.
enum NoteStyle {
    static let colours = ["putih", "kuning", "pink", "biru", "hijau"]
    static let sizes = ["besar", "kecil"]
    static let styles = ["tebal", "garis", "lingkar", "kotak", "coret", "cetak"]
    private static let known = Set(colours + sizes + styles)

    /// A code in the text: its range, and the words in it (empty for {/}).
    struct Mark { let range: NSRange; let tags: [String] }

    private static let pattern = try! NSRegularExpression(pattern: "\\{([^{}\\n]*)\\}")

    static func marks(_ s: NSString, in range: NSRange) -> [Mark] {
        pattern.matches(in: s as String, range: range).compactMap { m in
            let inside = s.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces).lowercased()
            if inside == "/" { return Mark(range: m.range, tags: []) }
            let words = inside.split(separator: " ").map(String.init)
            return !words.isEmpty && words.allSatisfy(known.contains) ? Mark(range: m.range, tags: words) : nil
        }
    }

    /// The line as it reads, without its codes (the search's subtitle).
    static func plain(_ line: String) -> String {
        let s = line as NSString
        var out = "", at = 0
        for m in marks(s, in: NSRange(location: 0, length: s.length)) {
            out += s.substring(with: NSRange(location: at, length: m.range.location - at))
            at = NSMaxRange(m.range)
        }
        return out + s.substring(from: at)
    }

    /// Where the words of a line start: after "- ", "x ", "# " and the like.
    private static let prefix = try! NSRegularExpression(pattern: "^\\s*(?:\\[[xX ]?\\]\\s*|[xX✓]\\s+|[-•*·]\\s*|#+\\s*)?")
    private static func body(_ s: NSString, line: NSRange) -> NSRange {
        let p = prefix.firstMatch(in: s as String, range: line)?.range.length ?? 0
        return NSRange(location: line.location + p, length: line.length - p)
    }

    /// The line ranges a selection touches, without their line breaks.
    private static func lines(_ s: NSString, _ sel: NSRange) -> [NSRange] {
        var out: [NSRange] = []
        let whole = s.lineRange(for: sel)
        s.enumerateSubstrings(in: whole, options: [.byLines, .substringNotRequired]) { _, r, _, _ in out.append(r) }
        return out.isEmpty ? [NSRange(location: whole.location, length: 0)] : out
    }

    /// The tags in force at `loc` of a line.
    static func tags(at loc: Int, _ s: NSString, line: NSRange) -> [String] {
        var t: [String] = []
        for m in marks(s, in: line) where NSMaxRange(m.range) <= loc { t = m.tags }
        return t
    }

    /// The tags at the caret, for lighting the buttons.
    static func active(in tv: NSTextView) -> [String] {
        let s = tv.string as NSString, loc = tv.selectedRange().location
        guard let line = lines(s, NSRange(location: loc, length: 0)).first else { return [] }
        return tags(at: max(loc, body(s, line: line).location), s, line: line)
    }

    /// Adds `tag` (or takes it off when it is there); a colour or a size replaces the one before.
    static func toggle(_ tags: [String], _ tag: String) -> [String] {
        if tags.contains(tag) { return tags.filter { $0 != tag } }
        let group = colours.contains(tag) ? colours : sizes.contains(tag) ? sizes : [tag]
        let kept = tags.filter { !group.contains($0) }
        return tag == "putih" ? kept : kept + [tag]
    }

    private static func code(_ tags: [String]) -> String { tags.isEmpty ? "{/}" : "{" + tags.joined(separator: " ") + "}" }

    /// The button `tag` on the selection: every selected stretch of each line, or the whole line
    /// under the caret when nothing is selected. One undo step; the words stay selected.
    static func apply(_ tag: String, in tv: NSTextView) {
        let s = tv.string as NSString, sel = tv.selectedRange()
        var edits: [(NSRange, String)] = []
        for line in lines(s, sel) {
            let b = body(s, line: line)
            var part = sel.length == 0 ? b : NSIntersectionRange(sel, b)
            if sel.length > 0 && part.length == 0 { continue }
            let ms = marks(s, in: line)
            let lead = ms.first { $0.range.location == b.location }
            // nothing selected, or everything after the line's own code: the whole line
            let wholeLine = sel.length == 0 || (part.location <= (lead.map { NSMaxRange($0.range) } ?? b.location) && NSMaxRange(part) == NSMaxRange(b))
            // codes at the edges belong to the words they style, not to the selection
            while let m = ms.first(where: { $0.range.location == part.location && NSMaxRange($0.range) <= NSMaxRange(part) }) {
                part = NSRange(location: NSMaxRange(m.range), length: NSMaxRange(part) - NSMaxRange(m.range))
            }
            while let m = ms.first(where: { NSMaxRange($0.range) == NSMaxRange(part) && $0.range.location >= part.location }) {
                part.length = m.range.location - part.location
            }
            if wholeLine {
                // the line's own code, right after its "- ": change it, or put one in
                if let m = ms.first(where: { $0.range.location == b.location }) {
                    let t = toggle(m.tags, tag)
                    edits.append((m.range, t.isEmpty ? "" : code(t)))
                } else {
                    edits.append((NSRange(location: b.location, length: 0), code(toggle([], tag))))
                }
                continue
            }
            let before = tags(at: part.location, s, line: line)
            // a stretch that already has its own code just before and its end right after: change that code
            if let m = ms.first(where: { NSMaxRange($0.range) == part.location }),
               NSMaxRange(part) == NSMaxRange(line) || ms.contains(where: { $0.range.location == NSMaxRange(part) }) {
                let t = toggle(m.tags, tag)
                edits.append((m.range, code(t)))
                continue
            }
            let after = tags(at: NSMaxRange(part), s, line: line)
            edits.append((NSRange(location: part.location, length: 0), code(toggle(before, tag))))
            if NSMaxRange(part) < NSMaxRange(line) { edits.append((NSRange(location: NSMaxRange(part), length: 0), code(after))) }
        }
        guard !edits.isEmpty else { return }
        edits.sort { $0.0.location < $1.0.location }
        guard tv.shouldChangeText(inRanges: edits.map { NSValue(range: $0.0) }, replacementStrings: edits.map(\.1)) else { return }
        tv.textStorage?.beginEditing()
        for (r, t) in edits.reversed() { tv.textStorage?.replaceCharacters(in: r, with: t) }
        tv.textStorage?.endEditing()
        tv.didChangeText()
        // a code put in at the selection's start goes before it, one at its end after it
        func moved(_ loc: Int, start: Bool) -> Int {
            var shift = 0
            for (r, t) in edits where r.location < loc || (r.location == loc && r.length == 0 && start) || (r.length > 0 && NSMaxRange(r) <= loc) {
                shift += (t as NSString).length - r.length
            }
            return loc + shift
        }
        let a = moved(sel.location, start: true), z = moved(NSMaxRange(sel), start: false)
        tv.setSelectedRange(NSRange(location: a, length: max(0, z - a)))
    }

    // ------------------------------------------------------------------ the page in the island
    /// Each chalk as it shows on the black page.
    static func ink(_ colour: String?) -> NSColor {
        switch colour {
        case "kuning": return NSColor(srgbRed: 1, green: 0.84, blue: 0.04, alpha: 1)
        case "pink": return NSColor(srgbRed: 1, green: 0.48, blue: 0.70, alpha: 1)
        case "biru": return NSColor(srgbRed: 0.39, green: 0.76, blue: 1, alpha: 1)
        case "hijau": return NSColor(srgbRed: 0.30, green: 0.85, blue: 0.44, alpha: 1)
        default: return UI.nsText
        }
    }

    static func font(_ tags: [String], base: CGFloat = 14.5) -> NSFont {
        let size = base * (tags.contains("besar") ? 1.22 : tags.contains("kecil") ? 0.82 : 1)
        if tags.contains("cetak") { return NSFont(name: "AlfaSlabOne-Regular", size: size * 0.92) ?? NSFont(name: "Rockwell-Bold", size: size) ?? .systemFont(ofSize: size, weight: .black) }
        return .systemFont(ofSize: size, weight: tags.contains("tebal") ? .bold : .regular)
    }

    /// Gives the text on the page the look its codes ask for; the codes themselves small and faint.
    static func paint(_ tv: NSTextView) {
        guard let store = tv.textStorage else { return }
        let s = tv.string as NSString, all = NSRange(location: 0, length: s.length)
        let para = tv.defaultParagraphStyle ?? .default
        let plain: [NSAttributedString.Key: Any] = [.font: font([]), .foregroundColor: UI.nsText, .paragraphStyle: para]
        store.beginEditing()
        store.setAttributes(plain, range: all)
        for line in lines(s, all) {
            var at = line.location, t: [String] = []
            func look(_ r: NSRange) {
                guard r.length > 0, !t.isEmpty else { return }
                var a: [NSAttributedString.Key: Any] = [.font: font(t), .foregroundColor: ink(t.first { colours.contains($0) }), .paragraphStyle: para]
                if t.contains("garis") { a[.underlineStyle] = NSUnderlineStyle.single.rawValue }
                if t.contains("coret") { a[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
                if t.contains("lingkar") { a[.backgroundColor] = NSColor.white.withAlphaComponent(0.16) }
                if t.contains("kotak") { a[.backgroundColor] = NSColor.white.withAlphaComponent(0.10) }
                store.setAttributes(a, range: r)
            }
            for m in marks(s, in: line) {
                look(NSRange(location: at, length: m.range.location - at))
                store.setAttributes([.font: NSFont.systemFont(ofSize: 10.5), .foregroundColor: UI.nsSoft.withAlphaComponent(0.45), .paragraphStyle: para], range: m.range)
                t = m.tags; at = NSMaxRange(m.range)
            }
            look(NSRange(location: at, length: NSMaxRange(line) - at))
        }
        store.endEditing()
        tv.typingAttributes = plain
    }
}
