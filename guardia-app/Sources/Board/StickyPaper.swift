import AppKit

extension NSColor {
    convenience init(hex: String, alpha: CGFloat = 1) {
        let n = Int(hex.dropFirst(), radix: 16) ?? 0
        self.init(srgbRed: CGFloat((n >> 16) & 255) / 255, green: CGFloat((n >> 8) & 255) / 255, blue: CGFloat(n & 255) / 255, alpha: alpha)
    }
    func mixed(_ o: NSColor, _ t: CGFloat) -> NSColor { blended(withFraction: t, of: o) ?? self }
}

extension NoteLook {
    static let ink = NSColor(hex: "#2B1C14")
    private static let paperPens = ["kuning": "#94620B", "pink": "#A8362B", "biru": "#2C5C80", "hijau": "#3D6E40"]

    /// Ink on a sticky, in room points. `print` turns a colour into what the light of the room makes of
    /// it: needed for letters that are drawn over a finished picture (while writing), not for the picture.
    static func paper(k: CGFloat = 1, print: (NSColor) -> NSColor = { $0 }) -> NoteLook {
        var l = NoteLook()
        l.k = k
        l.text = print(ink); l.soft = print(ink).withAlphaComponent(0.5)
        l.tick = print(NSColor(hex: "#4D7A4F")); l.under = print(Theme.terracotta); l.ring = print(Theme.mutedRed)
        l.pens = paperPens.mapValues { print(NSColor(hex: $0)) }
        l.select = print(NSColor(hex: "#8FA9BE")).withAlphaComponent(0.45)
        return l
    }

    /// White on the black island.
    static let island: NoteLook = {
        var l = NoteLook()
        l.ink = false
        l.size = 14.5; l.titleSize = 19; l.line = 22; l.space = 3; l.indent = 25
        l.text = UI.nsText; l.soft = NSColor(white: 1, alpha: 0.42); l.tick = NSColor(srgbRed: 0.35, green: 0.82, blue: 0.45, alpha: 1); l.under = .clear
        l.pens = ["kuning": "#FFD84D", "pink": "#FF9EB5", "biru": "#7FC4FF", "hijau": "#8BE28B"].mapValues { NSColor(hex: $0) }
        l.ring = l.text
        l.select = UI.nsBlue.withAlphaComponent(0.45)
        return l
    }()
}

/// One sticky at one size: what is written on it, laid out, and its drawing. In room points, from
/// its own top left corner.
struct StickyPaper {
    static let colours = ["kuning": "#F3D77C", "pink": "#EDB1A2", "biru": "#AFCADB", "hijau": "#BFD09A", "krem": "#F0E4C8"]
    /// Room around the paper in its picture: the shadow, the pin.
    static let margin: CGFloat = 14
    static let inset = NSEdgeInsets(top: 20, left: 16, bottom: 15, right: 14)
    static let look = NoteLook.paper()

    let sticky: Stickies.Sticky, size: CGSize
    private let layout: NoteLayout, glyphs: NSRange
    /// Lines that didn't fit.
    let hidden: Int

    /// How tall it is with everything on it, at a width.
    static func height(_ s: Stickies.Sticky, width: CGFloat) -> CGFloat {
        let e = inset
        return NoteLayout(s.text, look: look, width: width - e.left - e.right).size.height + e.top + e.bottom
    }

    init(_ s: Stickies.Sticky, size: CGSize) {
        sticky = s; self.size = size
        let e = StickyPaper.inset, room = size.height - e.top - e.bottom + 3
        layout = NoteLayout(s.text, look: StickyPaper.look, width: size.width - e.left - e.right)
        let all = layout.fit(room), cut = all.hidden > 0 ? layout.fit(room - 19) : all
        glyphs = cut.glyphs; hidden = cut.hidden
    }

    /// The boxes one can tick: the line of the note, and where.
    var boxes: [(line: Int, rect: CGRect)] {
        let e = StickyPaper.inset
        return layout.boxes(glyphs).map { ($0.line, $0.rect.offsetBy(dx: e.left, dy: e.top)) }
    }

    /// Which letter is at a place on it.
    func index(at p: CGPoint) -> Int {
        let e = StickyPaper.inset
        return layout.index(at: CGPoint(x: p.x - e.left, y: p.y - e.top))
    }

    /// The picture of it at `place` in the room, `margin` around it.
    func picture(_ grade: Grade, at place: CGPoint, scale: CGFloat) -> CGImage? {
        let m = StickyPaper.margin
        return grade.picture(CGRect(x: place.x - m, y: place.y - m, width: size.width + 2 * m, height: size.height + 2 * m), scale: scale) { ctx in
            ctx.translateBy(x: place.x, y: place.y)
            StickyPaper.sheet(sticky.colour, id: sticky.id, size: size, in: ctx)
            let e = StickyPaper.inset
            layout.draw(glyphs, at: CGPoint(x: e.left, y: e.top), in: ctx)
            if hidden > 0 { StickyPaper.words("+\(hidden) lagi", at: CGPoint(x: e.left + 1, y: size.height - 12), size: 14, color: NoteLook.ink.withAlphaComponent(0.62), in: ctx) }
        }
    }

    // ------------------------------------------------------------------ the paper
    static func sheet(_ colour: String, id: String, size: CGSize, in ctx: CGContext) {
        let w = size.width, h = size.height, col = NSColor(hex: colours[colour] ?? "#F0E4C8"), seed = 7 + (Int(id) ?? 3) * 11
        func fill(_ p: [CGPoint], _ c: NSColor) { ctx.addLines(between: p); ctx.closePath(); ctx.setFillColor(c.cgColor); ctx.fillPath() }
        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        fill([P(7, 10), P(w + 5, 10), P(w + 6, h - 2), P(w - 11, h + 8), P(5, h + 7)], NSColor(srgbRed: 45 / 255, green: 42 / 255, blue: 66 / 255, alpha: 0.3))
        let sheet = [P(0, 0), P(w, 0), P(w, h - 16), P(w - 18, h), P(0, h)], brown = NSColor(hex: "#A9762F")
        fill(sheet, col)
        fill([P(0, 0), P(w, 0), P(w, 13), P(0, 13)], col.mixed(brown, 0.16))
        fill([P(w, h - 16), P(w - 18, h), P(w - 15, h - 13)], col.mixed(NSColor(hex: "#6B4A2A"), 0.32))
        Ink.edges(sheet, width: 1.9, color: NoteLook.ink, seed: seed, over: 1.4, in: ctx)
        Ink.stroke([P(w, h - 16), P(w - 15, h - 13), P(w - 18, h)], width: 1.4, color: NoteLook.ink, seed: seed, taper: 0, in: ctx)
        let x = w / 2, pin = [Theme.mutedRed, Theme.mustard, Theme.teal][(Int(id) ?? 0) % 3]
        ctx.setFillColor(NSColor(srgbRed: 45 / 255, green: 42 / 255, blue: 66 / 255, alpha: 0.3).cgColor); ctx.fillEllipse(in: CGRect(x: x - 5, y: -3, width: 14, height: 14))
        ctx.setFillColor(pin.cgColor); ctx.fillEllipse(in: CGRect(x: x - 7, y: -7, width: 14, height: 14))
        Ink.stroke(Ink.ellipse(CGRect(x: x - 7, y: -7, width: 14, height: 14)), width: 1.7, color: NoteLook.ink, seed: seed, taper: 0, in: ctx)
        ctx.setFillColor(NSColor(hex: "#FFF3DD").cgColor); ctx.fillEllipse(in: CGRect(x: x - 4.1, y: -4, width: 3.8, height: 3.2))
    }

    /// Words by hand, with their baseline at `p`.
    enum Side { case left, middle, right }
    @discardableResult
    static func words(_ s: String, at p: CGPoint, size: CGFloat, weight: NSFont.Weight = .bold, color: NSColor = NoteLook.ink, side: Side = .left, font: NSFont? = nil, in ctx: CGContext) -> CGFloat {
        let f = font ?? Ink.font(size, weight: weight)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: color]))
        let w = CTLineGetTypographicBounds(line, nil, nil, nil)
        ctx.saveGState()
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: p.x - (side == .left ? 0 : side == .middle ? w / 2 : w), y: p.y)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
        return w
    }
}
