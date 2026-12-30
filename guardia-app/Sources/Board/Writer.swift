import AppKit

// A sticky that is being written on: the same paper, loose and straight, as tall as its words need,
// and under it a strip with the papers, the inks, a few ways of writing and the bin.
final class Writer {
    let id: String
    /// What was on it before.
    let was: String
    private unowned let board: BoardView
    private var sticky: Stickies.Sticky
    private let from: CGRect
    private let sheet: Printed, strip: Strip
    private let scroll = NSScrollView(), editor: NoteTextView
    private var frame = CGRect.zero
    var text: String { editor.text }

    init(_ b: BoardView, _ s: Stickies.Sticky, from: CGRect) {
        board = b; id = s.id; was = s.text; sticky = s; self.from = from
        sheet = Printed(b); strip = Strip(b)
        editor = NoteTextView(width: 100)
        sheet.layer?.zPosition = 20; strip.layer?.zPosition = 21; scroll.wantsLayer = true; scroll.layer?.zPosition = 22
        scroll.drawsBackground = false; scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true; scroll.scrollerStyle = .overlay; scroll.verticalScrollElasticity = .none
        scroll.documentView = editor
        editor.setAccessibilityLabel("Isi catatan")
        editor.onText = { [weak self] t in guard let self else { return }; self.board.store.set(self.id, text: t); self.fit() }
        editor.onPens = { [weak self] p in self?.strip.pens = p }
        editor.onDone = { [weak self] in self?.board.stopWriting() }
        strip.paper = s.colour
        strip.pick = { [weak self] i in self?.picked(i) }
    }

    func begin(_ letter: Int?) {
        fit()                                   // its width first, then the words
        editor.look = look()
        editor.show(sticky.text)
        fit()
        board.addSubview(sheet); board.addSubview(strip); board.addSubview(scroll)
        board.window?.makeFirstResponder(editor)
        if let letter { editor.setSelectedRange(NSRange(location: min(letter, (editor.string as NSString).length), length: 0)) }
        editor.scrollRangeToVisible(editor.selectedRange())
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let pop = CABasicAnimation(keyPath: "transform.scale")
        pop.fromValue = 0.96; pop.duration = 0.16; pop.timingFunction = CAMediaTimingFunction(name: .easeOut)
        sheet.art.add(pop, forKey: "pop")
        for v in [strip, scroll] as [NSView] { v.alphaValue = 0; NSAnimationContext.runAnimationGroup { $0.duration = 0.16; v.animator().alphaValue = 1 } }
    }

    func end() { for v in [sheet, strip, scroll] as [NSView] { v.removeFromSuperview() } }

    func light() { editor.look = look(); strip.redraw(); paint() }

    /// The inks as they look in the light at this place.
    private func look() -> NoteLook {
        let at = SIMD2(Float(from.midX), Float(from.midY)), g = board.grade
        return .paper(k: board.k) { c in
            let s = c.usingColorSpace(.sRGB) ?? c, v = g.colour(SIMD3(Float(s.redComponent), Float(s.greenComponent), Float(s.blueComponent)), at: at)
            return NSColor(srgbRed: CGFloat(v.x), green: CGFloat(v.y), blue: CGFloat(v.z), alpha: s.alphaComponent)
        }
    }

    /// As tall as the words, inside the board; longer notes scroll.
    private func fit() {
        let e = StickyPaper.inset, b = BoardView.inside, k = board.k
        let w = max(from.width, 296)
        let need = editor.needs / k + e.top + e.bottom + 6, most = b.height - Strip.height - 12
        let h = min(most, max(110, from.height, (need / 11).rounded(.up) * 11))
        let f = CGRect(x: min(max(b.minX, from.midX - w / 2), b.maxX - w).rounded(), y: min(max(b.minY, from.minY), b.maxY - Strip.height - 12 - h).rounded(), width: w, height: h)
        guard f != frame else { return }
        frame = f
        paint()
        scroll.frame = board.local(CGRect(x: f.minX + e.left, y: f.minY + e.top, width: f.width - e.left - e.right + 8, height: f.height - e.top - 8))
        editor.setFrameSize(NSSize(width: scroll.contentSize.width - 8 * k, height: max(scroll.contentSize.height, editor.frame.height)))
        editor.minSize = NSSize(width: 0, height: scroll.contentSize.height)
        strip.put(CGRect(x: min(max(b.minX - 4, f.midX - Strip.width / 2), b.maxX + 4 - Strip.width).rounded(), y: f.maxY + 10, width: Strip.width, height: Strip.height), animated: false)
        strip.redraw()
    }

    private func paint() {
        let m = StickyPaper.margin, f = frame, s = sticky
        sheet.put(f.insetBy(dx: -m, dy: -m), animated: false)
        sheet.draw("\(s.colour) \(f)") { c in
            c.translateBy(x: f.minX, y: f.minY)
            StickyPaper.sheet(s.colour, id: s.id, size: f.size, in: c)
        }
    }

    private func picked(_ i: Strip.Item) {
        switch i {
        case .paper(let c): sticky.colour = c; strip.paper = c; paint(); board.store.set(id, colour: c)
        case .pen(let t): editor.pen(t)
        case .bin: board.discard(id); return
        }
        board.window?.makeFirstResponder(editor)
    }
}

/// The strip of paper with everything to write with.
final class Strip: Printed, NSViewToolTipOwner {
    enum Item: Equatable { case paper(String), pen(String), bin }
    static let cell: CGFloat = 25, height: CGFloat = 42, pad: CGFloat = 15, gap: CGFloat = 13
    static let groups: [[Item]] = [Stickies.colours.map { .paper($0) }, ["putih", "pink", "kuning", "hijau", "biru"].map { .pen($0) }, ["besar", "tebal", "garis", "lingkar", "coret"].map { .pen($0) }, [.bin]]
    static let width = pad * 2 + gap * CGFloat(groups.count - 1) + cell * CGFloat(groups.map(\.count).reduce(0, +))
    var paper = "" { didSet { if paper != oldValue { redraw() } } }
    var pens: Set<String> = [] { didSet { if pens != oldValue { redraw() } } }
    var pick: ((Item) -> Void)?

    override init(_ b: BoardView) { super.init(b); setAccessibilityElement(true); setAccessibilityRole(.toolbar); setAccessibilityLabel("Alat tulis") }
    required init?(coder: NSCoder) { fatalError("not from a nib") }

    private static func names(_ i: Item) -> String {
        switch i {
        case .paper(let c): return "Kertas \(c)"
        case .bin: return "Buang"
        case .pen(let t): return ["putih": "Tinta biasa", "pink": "Tinta merah", "kuning": "Tinta cokelat", "hijau": "Tinta hijau", "biru": "Tinta biru", "besar": "Besar", "tebal": "Tebal  ⌘B", "garis": "Garis bawah  ⌘U", "lingkar": "Lingkari", "coret": "Coret"][t] ?? t
        }
    }

    /// Every item with its place in the room.
    private var cells: [(Item, CGRect)] {
        var x = place.minX + Strip.pad, out: [(Item, CGRect)] = []
        for g in Strip.groups { for i in g { out.append((i, CGRect(x: x, y: place.minY + 6, width: Strip.cell, height: 28))); x += Strip.cell }; x += Strip.gap }
        return out
    }

    func redraw() {
        guard place.width > 0 else { return }
        removeAllToolTips()
        for (i, r) in cells { let l = board.local(r), o = frame.origin; addToolTip(l.offsetBy(dx: -o.x, dy: -o.y), owner: self, userData: nil); _ = i }
        let look = StickyPaper.look
        draw("\(paper) \(pens.sorted()) \(place)") { c in
            let r = CGRect(x: place.minX + 3, y: place.minY + 3, width: place.width - 9, height: place.height - 9)
            c.setFillColor(NSColor(srgbRed: 0.18, green: 0.16, blue: 0.26, alpha: 0.3).cgColor); c.fill(r.offsetBy(dx: 4, dy: 5))
            c.setFillColor(NSColor(hex: "#F5EDDB").cgColor); c.fill(r)
            Ink.box(r, width: 1.7, color: look.text, seed: 21, in: c)
            for (item, cell) in cells {
                let m = CGPoint(x: cell.midX, y: r.midY)
                var on = false
                if case .pen(let t) = item { on = t == "putih" ? pens.isDisjoint(with: NoteStyle.colours) : pens.contains(t) }
                if case .paper(let p) = item { on = p == paper }
                if on { c.setFillColor(NSColor(hex: "#D9C6A0").cgColor); c.addPath(CGPath(roundedRect: CGRect(x: m.x - 11.5, y: m.y - 12.5, width: 23, height: 25), cornerWidth: 5, cornerHeight: 5, transform: nil)); c.fillPath() }
                switch item {
                case .paper(let p):
                    let s = CGRect(x: m.x - 7, y: m.y - 7, width: 14, height: 14)
                    c.setFillColor(NSColor(hex: StickyPaper.colours[p] ?? "#F0E4C8").cgColor); c.fill(s)
                    Ink.box(s, width: 1.3, color: look.text, seed: Int(cell.minX), over: 0.8, in: c)
                case .pen(let t) where NoteStyle.colours.contains(t):
                    c.setFillColor((look.pens[t] ?? look.text).cgColor); c.fillEllipse(in: CGRect(x: m.x - 5.5, y: m.y - 5.5, width: 11, height: 11))
                case .pen("besar"): StickyPaper.words("a", at: CGPoint(x: m.x - 9, y: m.y + 6), size: 12, in: c); StickyPaper.words("A", at: CGPoint(x: m.x - 1.5, y: m.y + 6), size: 18, in: c)
                case .pen("tebal"): StickyPaper.words("B", at: CGPoint(x: m.x, y: m.y + 6), size: 18, weight: .heavy, side: .middle, in: c)
                case .pen("garis"):
                    StickyPaper.words("U", at: CGPoint(x: m.x, y: m.y + 4), size: 16, side: .middle, in: c)
                    Ink.stroke([CGPoint(x: m.x - 7, y: m.y + 8), CGPoint(x: m.x + 7, y: m.y + 7.4)], width: 1.6, color: look.text, in: c)
                case .pen("lingkar"):
                    StickyPaper.words("a", at: CGPoint(x: m.x, y: m.y + 4), size: 13, side: .middle, in: c)
                    Ink.stroke(Ink.ellipse(CGRect(x: m.x - 9, y: m.y - 8, width: 18, height: 16), from: -2.6, to: 4.1), width: 1.5, color: look.ring, seed: 2, in: c)
                case .pen(_):
                    StickyPaper.words("S", at: CGPoint(x: m.x, y: m.y + 6), size: 16, side: .middle, in: c)
                    Ink.stroke([CGPoint(x: m.x - 8, y: m.y + 0.6), CGPoint(x: m.x + 8, y: m.y - 0.4)], width: 1.6, color: look.text, in: c)
                case .bin:
                    let b = [CGPoint(x: m.x - 6, y: m.y - 4), CGPoint(x: m.x - 4.6, y: m.y + 8), CGPoint(x: m.x + 4.6, y: m.y + 8), CGPoint(x: m.x + 6, y: m.y - 4)], red = look.pens["pink"] ?? look.text
                    Ink.stroke(b, width: 1.7, color: red, seed: 3, taper: 0.1, in: c)
                    Ink.stroke([CGPoint(x: m.x - 8, y: m.y - 5), CGPoint(x: m.x + 8, y: m.y - 5.4)], width: 1.8, color: red, seed: 4, taper: 0.1, in: c)
                    Ink.stroke([CGPoint(x: m.x - 2.6, y: m.y - 5.4), CGPoint(x: m.x - 2, y: m.y - 8.4), CGPoint(x: m.x + 2, y: m.y - 8.4), CGPoint(x: m.x + 2.6, y: m.y - 5.4)], width: 1.5, color: red, seed: 5, taper: 0, in: c)
                    for d in [-1.9, 1.9] { Ink.stroke([CGPoint(x: m.x + d, y: m.y - 1), CGPoint(x: m.x + d * 0.8, y: m.y + 5)], width: 1.3, color: red, seed: 6, in: c) }
                }
            }
        }
    }

    func view(_ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint, userData data: UnsafeMutableRawPointer?) -> String {
        let p = board.room(board.convert(point, from: self))
        return cells.first { $0.1.insetBy(dx: 0, dy: -6).contains(p) }.map { Strip.names($0.0) } ?? ""
    }
    override func mouseDown(with e: NSEvent) {
        let p = spot(e)
        if let i = cells.first(where: { $0.1.insetBy(dx: 0, dy: -6).contains(p) })?.0 { pick?(i) }
    }
}
