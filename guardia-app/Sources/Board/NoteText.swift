import AppKit

extension NSAttributedString.Key {
    /// The box in front of a point: true when it is ticked.
    static let noteBox = NSAttributedString.Key("guardia.box")
    /// Drawn by hand over the words: lingkar, kotak, coret, garis, judul (space between them).
    static let noteWay = NSAttributedString.Key("guardia.way")
}

/// How a note looks where it is read or written: ink on a sticky, or white on the black island.
struct NoteLook {
    var ink = true                       // drawn by hand, in Shantell Sans
    var size: CGFloat = 16.5, titleSize: CGFloat = 21
    var line: CGFloat = 22, space: CGFloat = 5
    var indent: CGFloat = 23
    var text = NSColor.black, soft = NSColor.gray, tick = NSColor.green, under = NSColor.red, ring = NSColor.red, select = NSColor.selectedTextBackgroundColor
    var pens: [String: NSColor] = [:]
    var k: CGFloat = 1                   // points of the screen per point of the room

    func colour(_ tags: [String]) -> NSColor { tags.compactMap { pens[$0] }.first ?? text }
    func font(_ tags: [String], title: Bool = false) -> NSFont {
        let s = (title ? titleSize : size) * k * (tags.contains("besar") ? 1.24 : tags.contains("kecil") ? 0.82 : 1)
        if tags.contains("cetak") { return NSFont(name: "AlfaSlabOne-Regular", size: s * 0.9) ?? NSFont(name: "Rockwell-Bold", size: s) ?? .systemFont(ofSize: s, weight: .black) }
        let bold = title || tags.contains("tebal")
        return ink ? Ink.font(s, weight: bold ? .heavy : .semibold) : .systemFont(ofSize: s, weight: title ? .semibold : bold ? .bold : .regular)
    }

    // the box itself is drawn; its letter only takes up room, small enough never to move the line
    private var boxFont: NSFont { NSFont(name: "AppleSymbols", size: size * k * 0.6) ?? .systemFont(ofSize: size * k * 0.6) }

    private func para(_ kind: NoteLines.Kind) -> NSParagraphStyle {
        let p = NSMutableParagraphStyle()
        let h = (kind == .title ? (line * titleSize / size * 0.98).rounded() : line) * k
        p.minimumLineHeight = h; p.maximumLineHeight = h
        p.paragraphSpacing = (kind == .title ? space + 3 : space) * k
        if kind == .todo || kind == .done {
            p.tabStops = [NSTextTab(textAlignment: .left, location: indent * k)]
            p.headIndent = indent * k
        }
        return p
    }

    // ------------------------------------------------------------------ the look of the words
    static func kind(_ line: String, first: Bool) -> NoteLines.Kind {
        if first { return .title }
        if line.hasPrefix("☐") { return .todo }
        if line.hasPrefix("☑") { return .done }
        return line.hasPrefix("#") ? .heading : .plain
    }

    /// Gives every letter its look: its line's and its pens'. The same for reading and for writing.
    func paint(_ s: NSMutableAttributedString) {
        guard s.length > 0 else { return }
        s.beginEditing()
        let whole = NSRange(location: 0, length: s.length)
        s.removeAttribute(.noteBox, range: whole)
        s.removeAttribute(.noteWay, range: whole)
        // a sticky that is only a title is just words: the line under a title parts it from what follows
        let more = s.string.contains("\n")
        var at = 0
        for (i, l) in s.string.components(separatedBy: "\n").enumerated() {
            let kind = NoteLook.kind(l, first: i == 0), n = (l as NSString).length, lead = NoteStyle.body(l)
            let title = kind == .title || kind == .heading
            s.addAttributes([.font: font([], title: title), .foregroundColor: kind == .heading ? soft : text, .paragraphStyle: para(kind)],
                            range: NSRange(location: at, length: min(n + 1, s.length - at)))
            if kind == .todo || kind == .done, n > 0 { s.addAttributes([.foregroundColor: NSColor.clear, .font: boxFont, .noteBox: kind == .done], range: NSRange(location: at, length: 1)) }
            if n > lead {
                var runs: [(NSRange, [String])] = []
                s.enumerateAttribute(.noteTags, in: NSRange(location: at + lead, length: n - lead)) { v, r, _ in runs.append((r, NoteStyle.tags(v as? String))) }
                for (r, tags) in runs {
                    var ways = tags.filter { ["garis", "lingkar", "kotak", "coret"].contains($0) }
                    if kind == .done, !ways.contains("coret") { ways.append("coret") }
                    if title && more { ways.append("judul") }
                    s.addAttributes([.font: font(tags, title: title), .foregroundColor: kind == .done ? soft : colour(tags)], range: r)
                    if !ways.isEmpty { s.addAttribute(.noteWay, value: ways.joined(separator: " "), range: r) }
                }
            }
            at += n + 1
        }
        s.endEditing()
    }

    /// A note for reading.
    func read(_ text: String) -> NSAttributedString {
        let s = NoteStyle.open(text)
        paint(s)
        return s
    }

    /// What the next letter in a line looks like.
    func typing(_ kind: NoteLines.Kind, next tags: [String]) -> [NSAttributedString.Key: Any] {
        [.font: font(tags, title: kind == .title || kind == .heading), .foregroundColor: colour(tags), .paragraphStyle: para(kind)]
    }

    // ------------------------------------------------------------------ what is drawn by hand
    /// The boxes, ticks, rings and lines of the laid-out text. The words themselves are drawn by the layout manager.
    func decorate(_ lm: NSLayoutManager, _ box: NSTextContainer, at o: CGPoint, glyphs: NSRange, in ctx: CGContext) {
        guard let store = lm.textStorage, glyphs.length > 0 else { return }
        let chars = lm.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        store.enumerateAttribute(.noteBox, in: chars) { v, r, _ in
            guard let done = v as? Bool else { return }
            let b = boxRect(lm, char: r.location).offsetBy(dx: o.x, dy: o.y), seed = 3 + r.location % 40
            if ink {
                for (n, e) in [(CGPoint(x: b.minX, y: b.minY), CGPoint(x: b.maxX, y: b.minY)), (CGPoint(x: b.maxX, y: b.minY), CGPoint(x: b.maxX, y: b.maxY)),
                               (CGPoint(x: b.maxX, y: b.maxY), CGPoint(x: b.minX, y: b.maxY)), (CGPoint(x: b.minX, y: b.maxY), CGPoint(x: b.minX, y: b.minY))].enumerated() {
                    Ink.stroke([e.0, e.1], width: 1.5 * k, color: text, seed: seed + n, taper: 0.35, wobble: 0.3 * k, in: ctx)
                }
                if done { Ink.stroke([CGPoint(x: b.minX + 1 * k, y: b.midY), CGPoint(x: b.minX + 6 * k, y: b.maxY - 1 * k), CGPoint(x: b.maxX + 3 * k, y: b.minY - 3 * k)], width: 2.4 * k, color: tick, seed: seed, taper: 0.4, in: ctx) }
            } else {
                let path = CGPath(roundedRect: b, cornerWidth: 4, cornerHeight: 4, transform: nil)
                ctx.addPath(path)
                if done { ctx.setFillColor(tick.cgColor); ctx.fillPath() } else { ctx.setStrokeColor(soft.cgColor); ctx.setLineWidth(1.4); ctx.strokePath() }
                if done {
                    ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.85).cgColor); ctx.setLineWidth(1.8); ctx.setLineCap(.round); ctx.setLineJoin(.round)
                    ctx.move(to: CGPoint(x: b.minX + 3.4, y: b.midY + 0.3)); ctx.addLine(to: CGPoint(x: b.minX + 6, y: b.maxY - 3.8)); ctx.addLine(to: CGPoint(x: b.maxX - 3.2, y: b.minY + 4)); ctx.strokePath()
                }
            }
        }
        store.enumerateAttribute(.noteWay, in: chars) { v, r, _ in
            guard let ways = (v as? String)?.split(separator: " ") else { return }
            let colour = store.attribute(.foregroundColor, at: r.location, effectiveRange: nil) as? NSColor ?? text
            let font = store.attribute(.font, at: r.location, effectiveRange: nil) as? NSFont ?? self.font([])
            for (n, l) in lineRects(lm, box, r).enumerated() {
                let y = l.baseline + o.y, a = l.x0 + o.x, z = l.x1 + o.x, seed = 11 + r.location % 60 + n
                guard z - a > 2 else { continue }
                func rule(_ dy: CGFloat, _ w: CGFloat, _ c: NSColor, over: CGFloat = 1) {
                    if ink { Ink.stroke([CGPoint(x: a - over * k, y: y + dy * k), CGPoint(x: z + over * k, y: y + (dy - 0.8) * k)], width: w * k, color: c, seed: seed, taper: 0.4, wobble: 0.6 * k, in: ctx) }
                    else { ctx.setFillColor(c.cgColor); ctx.fill(CGRect(x: a, y: y + dy, width: z - a, height: 1.2)) }
                }
                if ways.contains("judul"), ink { rule(7, 2, under, over: 2) }
                if ways.contains("garis") { rule(ink ? 4 : 3, 1.6, colour) }
                if ways.contains("coret") { rule(-font.xHeight / k * 0.5, 1.5, colour.withAlphaComponent(colour.alphaComponent * 0.85), over: 2) }
                let around = CGRect(x: a, y: y - font.capHeight - 3 * k, width: z - a, height: font.capHeight + 7 * k).insetBy(dx: -5 * k, dy: -2 * k)
                if ways.contains("lingkar") {
                    let e = around.insetBy(dx: -4 * k, dy: -1.5 * k)
                    if ink { Ink.stroke(Ink.ellipse(e, from: -2.6, to: 4.1), width: 1.8 * k, color: colour == text ? ring : colour, seed: seed, taper: 0.6, wobble: 0.7 * k, in: ctx) }
                    else { ctx.setStrokeColor(colour.cgColor); ctx.setLineWidth(1.3); ctx.strokeEllipse(in: e) }
                }
                if ways.contains("kotak") {
                    if ink { Ink.box(around, width: 1.6 * k, color: colour, seed: seed, in: ctx) }
                    else { ctx.setStrokeColor(colour.cgColor); ctx.setLineWidth(1.3); ctx.addPath(CGPath(roundedRect: around, cornerWidth: 4, cornerHeight: 4, transform: nil)); ctx.strokePath() }
                }
            }
        }
    }

    /// The box of the point whose "☐" is at `char`, in the layout's own points.
    func boxRect(_ lm: NSLayoutManager, char: Int) -> CGRect {
        let g = lm.glyphIndexForCharacter(at: char), l = lm.lineFragmentRect(forGlyphAt: g, effectiveRange: nil), b = l.minY + lm.location(forGlyphAt: g).y
        let s: CGFloat = (ink ? 13 : 15) * k
        return CGRect(x: l.minX + 1.5 * k, y: b - s + (ink ? 1 : 2) * k, width: s, height: s)
    }

    /// Where each stretch of `r` stands: a line's baseline and its two ends.
    private func lineRects(_ lm: NSLayoutManager, _ box: NSTextContainer, _ r: NSRange) -> [(baseline: CGFloat, x0: CGFloat, x1: CGFloat)] {
        var out: [(CGFloat, CGFloat, CGFloat)] = []
        let s = lm.textStorage!.string as NSString
        let all = lm.glyphRange(forCharacterRange: r, actualCharacterRange: nil)
        lm.enumerateLineFragments(forGlyphRange: all) { l, used, _, gr, _ in
            var part = lm.characterRange(forGlyphRange: NSIntersectionRange(gr, all), actualGlyphRange: nil)
            // no line under the spaces at the ends
            while part.length > 0, CharacterSet.whitespacesAndNewlines.contains(UnicodeScalar(s.character(at: NSMaxRange(part) - 1)) ?? "a") { part.length -= 1 }
            while part.length > 0, CharacterSet.whitespacesAndNewlines.contains(UnicodeScalar(s.character(at: part.location)) ?? "a") { part.location += 1; part.length -= 1 }
            guard part.length > 0 else { return }
            let g = lm.glyphRange(forCharacterRange: part, actualCharacterRange: nil), next = NSMaxRange(g), at = lm.location(forGlyphAt: g.location)
            // up to where the next letter starts, or to the end of what the line holds
            let end = next < NSMaxRange(gr) && s.character(at: NSMaxRange(part)) != 10 ? l.minX + lm.location(forGlyphAt: next).x : used.maxX
            out.append((l.minY + at.y, l.minX + at.x, end))
        }
        return out
    }
}

/// A note laid out for reading at some width.
final class NoteLayout {
    let store: NSTextStorage, lm = NSLayoutManager(), box: NSTextContainer
    let look: NoteLook

    init(_ text: String, look: NoteLook, width: CGFloat) {
        self.look = look
        store = NSTextStorage(attributedString: look.read(text))
        box = NSTextContainer(size: NSSize(width: width, height: .greatestFiniteMagnitude))
        box.lineFragmentPadding = 0
        store.addLayoutManager(lm)
        lm.addTextContainer(box)
        lm.ensureLayout(for: box)
    }
    var size: CGSize { let r = lm.usedRect(for: box); return CGSize(width: ceil(r.maxX), height: ceil(r.maxY)) }

    /// The lines that fit in `height`, and how many paragraphs don't.
    func fit(_ height: CGFloat) -> (glyphs: NSRange, hidden: Int) {
        var end = 0
        lm.enumerateLineFragments(forGlyphRange: lm.glyphRange(for: box)) { _, used, _, r, stop in
            if used.maxY <= height + 0.5 { end = NSMaxRange(r) } else { stop.pointee = true }
        }
        let shown = NSRange(location: 0, length: end)
        guard end < lm.numberOfGlyphs else { return (shown, 0) }
        let rest = (store.string as NSString).substring(from: NSMaxRange(lm.characterRange(forGlyphRange: shown, actualGlyphRange: nil)))
        return (shown, max(1, rest.components(separatedBy: "\n").filter { !$0.allSatisfy { $0.isWhitespace || $0 == "☐" || $0 == "☑" } }.count))
    }

    func draw(_ glyphs: NSRange, at o: CGPoint, in ctx: CGContext) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        lm.drawGlyphs(forGlyphRange: glyphs, at: o)
        NSGraphicsContext.restoreGraphicsState()
        look.decorate(lm, box, at: o, glyphs: glyphs, in: ctx)
    }

    /// The letter at a place.
    func index(at p: CGPoint) -> Int {
        var part: CGFloat = 0
        let i = lm.characterIndex(for: p, in: box, fractionOfDistanceBetweenInsertionPoints: &part)
        return min(store.length, part > 0.5 && i < store.length && (store.string as NSString).character(at: i) != 10 ? i + 1 : i)
    }

    /// Every box that shows: which line of the note it ticks, and where it is.
    func boxes(_ glyphs: NSRange) -> [(line: Int, rect: CGRect)] {
        var out: [(Int, CGRect)] = []
        let s = store.string as NSString, chars = lm.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        store.enumerateAttribute(.noteBox, in: chars) { v, r, _ in
            guard v != nil else { return }
            let line = s.substring(to: r.location).components(separatedBy: "\n").count - 1
            out.append((line, look.boxRect(lm, char: r.location)))
        }
        return out
    }
}
