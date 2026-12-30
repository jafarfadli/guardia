import AppKit

// What hangs beside the stickies: photos, the alarms that are set, and the month. Drawn with the same
// ink on the same papers, printed in the light of its place. All of them can be clicked.

/// A thing on the board that is not a sticky: `paper` is where it is, its picture goes a little round it.
class Hanging: Printed {
    static let margin: CGFloat = 14
    private(set) var paper = CGRect.zero
    init(_ b: BoardView, _ name: String) { super.init(b); setAccessibilityElement(true); setAccessibilityRole(.button); setAccessibilityLabel(name) }
    required init?(coder: NSCoder) { fatalError("not from a nib") }

    func hang(_ r: CGRect, lean: CGFloat, _ key: String, fade: Double, _ make: @escaping (CGContext) -> Void) {
        paper = r
        put(r.insetBy(dx: -Hanging.margin, dy: -Hanging.margin), animated: false)
        self.lean = lean
        draw("\(r) \(key)", fade: fade, make)
    }
    func press(_ e: NSEvent?) {}
    override func hitTest(_ p: NSPoint) -> NSView? { !isHidden && board.local(paper).contains(p) ? self : nil }
    override func mouseDown(with e: NSEvent) {}
    override func mouseUp(with e: NSEvent) { if board.local(paper).contains(board.convert(e.locationInWindow, from: nil)) { press(e) } }
    override func accessibilityPerformPress() -> Bool { press(nil); return true }

    // ------------------------------------------------------------------ drawing
    static let shade = NSColor(srgbRed: 45 / 255, green: 42 / 255, blue: 66 / 255, alpha: 0.3)
    static func sheet(_ r: CGRect, _ col: String, seed: Int, in c: CGContext) {
        c.setFillColor(shade.cgColor); c.fill(r.offsetBy(dx: 5, dy: 6))
        c.setFillColor(NSColor(hex: col).cgColor); c.fill(r)
        Ink.box(r, width: 1.8, color: NoteLook.ink, seed: seed, over: 1.3, in: c)
    }
    static func pin(_ p: CGPoint, _ col: NSColor, seed: Int, in c: CGContext) {
        c.setFillColor(shade.cgColor); c.fillEllipse(in: CGRect(x: p.x - 4, y: p.y - 2, width: 12, height: 12))
        let r = CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)
        c.setFillColor(col.cgColor); c.fillEllipse(in: r)
        Ink.stroke(Ink.ellipse(r), width: 1.6, color: NoteLook.ink, seed: seed, taper: 0, in: c)
        c.setFillColor(NSColor(hex: "#FFF3DD").cgColor); c.fillEllipse(in: CGRect(x: p.x - 3.4, y: p.y - 3.4, width: 3.2, height: 2.8))
    }
    static func slab(_ size: CGFloat) -> NSFont { NSFont(name: "AlfaSlabOne-Regular", size: size) ?? Ink.font(size, weight: .heavy) }
}

/// A photo of your own, or one of the cats until there is one.
final class PhotoView: Hanging {
    let slot: Int
    private var over = false
    init(_ b: BoardView, slot: Int) {
        self.slot = slot
        super.init(b, "Foto \(slot + 1)")
        toolTip = "Klik untuk ganti foto, atau seret gambar ke sini"
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError("not from a nib") }

    static let sides: CGFloat = 7, foot: CGFloat = 19
    /// The paper takes the shape of the picture, within the room there is.
    static func paper(_ img: CGSize, in room: CGRect) -> CGRect {
        let shape = min(1.34, max(0.74, img.width / max(1, img.height)))
        var w = room.width - sides * 2, h = w / shape
        if h > room.height - sides - foot { h = room.height - sides - foot; w = h * shape }
        let s = CGSize(width: (w + sides * 2).rounded(), height: (h + sides + foot).rounded())
        return CGRect(x: (room.midX - s.width / 2).rounded(), y: room.minY, width: s.width, height: s.height)
    }

    func show(_ photos: Photos?, fade: Double) {
        let own = photos?.image(slot), cat = own == nil ? PhotoView.cats[slot] : nil
        guard let img = own ?? cat?.image else { isHidden = true; return }
        isHidden = false
        let size = own.map { CGSize(width: $0.width, height: $0.height) } ?? CGSize(width: 1, height: 1), r = PhotoView.paper(size, in: BoardLayout.photos[slot]), n = slot
        hang(r, lean: BoardLayout.photoTilt[slot], "\(photos?.slots[slot]?.file ?? "kucing") \(over)", fade: fade) { [over] c in
            Hanging.sheet(r, "#F4EEDD", seed: 31 + n, in: c)
            let i = CGRect(x: r.minX + PhotoView.sides, y: r.minY + PhotoView.sides, width: r.width - PhotoView.sides * 2, height: r.height - PhotoView.sides - PhotoView.foot)
            c.saveGState(); c.clip(to: i)
            c.setFillColor(NSColor(hex: cat?.back ?? "#3A2A20").cgColor); c.fill(i)
            // fills the frame; what is cut goes more from below than from above, where faces are
            let iw = CGFloat(img.width), ih = CGFloat(img.height), k = own == nil ? min(i.width / iw, i.height / ih) * 0.94 : max(i.width / iw, i.height / ih), w = iw * k, h = ih * k
            let at = own == nil ? CGRect(x: i.midX - w / 2, y: i.maxY - h + 1, width: w, height: h) : CGRect(x: i.midX - w / 2, y: i.minY - (h - i.height) * 0.35, width: w, height: h)
            c.interpolationQuality = .high
            c.translateBy(x: 0, y: at.minY + at.maxY); c.scaleBy(x: 1, y: -1)
            c.draw(img, in: at)
            c.restoreGState()
            Ink.box(i, width: 1.2, color: NoteLook.ink, seed: 40 + n, over: 0.6, in: c)
            if let cat { StickyPaper.words(cat.name, at: CGPoint(x: r.midX, y: r.maxY - 5.5), size: 11.5, side: .middle, in: c) }
            if over { c.setFillColor(NSColor(hex: "#F3D77C", alpha: 0.35).cgColor); c.fill(i) }
            Hanging.pin(CGPoint(x: r.midX, y: r.minY + 1), [Theme.teal, Theme.mutedRed, Theme.mustard][n % 3], seed: n, in: c)
        }
    }

    private static let cats: [(image: CGImage?, name: String, back: String)] = [("pet", "idle", 0, "Maestro", "#C98F3A"), ("maestra", "sleep", 0, "Maestra", "#4E7A72"), ("maestra", "groom", 1, "mandi", "#B4675A")].map { dir, pose, n, name, back in
        struct Sheet: Decodable { struct Anim: Decodable { let frames: Int }; let anims: [String: Anim] }
        guard let at = Bundle.main.resourceURL?.appendingPathComponent(dir), let d = try? Data(contentsOf: at.appendingPathComponent("pet.json")), let all = try? JSONDecoder().decode(Sheet.self, from: d),
              let frames = all.anims[pose]?.frames, let src = CGImageSourceCreateWithURL(at.appendingPathComponent(pose + ".png") as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return (nil, name, back) }
        let w = img.width / max(1, frames)
        return (img.cropping(to: CGRect(x: w * n, y: 0, width: w, height: img.height)).flatMap(PhotoView.trimmed), name, back)
    }

    /// Without the empty edges round it.
    private static func trimmed(_ img: CGImage) -> CGImage? {
        let w = img.width, h = img.height
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue), let raw = c.data else { return img }
        c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        let a = raw.assumingMemoryBound(to: UInt8.self)
        var x0 = w, x1 = 0, y0 = h, y1 = 0
        for y in 0..<h { for x in 0..<w where a[y * w + x] > 40 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
        return x1 > x0 && y1 > y0 ? img.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)) : img
    }

    // ------------------------------------------------------------------ the pointer
    override func press(_ e: NSEvent?) { if let e { menu(e) } else { board.controller.photos?.choose(slot) } }
    override func rightMouseDown(with e: NSEvent) { menu(e) }
    private func menu(_ e: NSEvent) {
        guard let photos = board.controller.photos else { return }
        let m = NSMenu(), n = slot, own = photos.slots[n] != nil
        m.addItem(MenuItem(own ? "Ganti foto…" : "Pasang foto…") { photos.choose(n) })
        if own { m.addItem(MenuItem("Lepas foto") { photos.clear(n) }) }
        m.popUp(positioning: nil, at: convert(e.locationInWindow, from: nil), in: self)
    }

    private func picture(_ info: NSDraggingInfo) -> URL? {
        let only: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true, .urlReadingContentsConformToTypes: ["public.image"]]
        return (info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: only) as? [URL])?.first
    }
    private func lit(_ on: Bool) { if on != over { over = on; show(board.controller.photos, fade: 0) } }
    override func draggingEntered(_ info: NSDraggingInfo) -> NSDragOperation { guard picture(info) != nil else { return [] }; lit(true); return .copy }
    override func draggingExited(_ info: NSDraggingInfo?) { lit(false) }
    override func draggingEnded(_ info: NSDraggingInfo) { lit(false) }
    override func performDragOperation(_ info: NSDraggingInfo) -> Bool { picture(info).map { board.controller.photos?.set(slot, from: $0) ?? false } ?? false }
}

/// The alarms set in the island, and the timer by the time it ends: a lined card.
final class AlarmCard: Hanging {
    struct Row: Equatable { let clock: String, label: String, timer: Bool }
    static let rows = 4
    override func press(_ e: NSEvent?) { board.controller.openAlarms?() }
    override func rightMouseDown(with e: NSEvent) { press(e) }

    func show(_ all: [Row], fade: Double) {
        toolTip = "Buka alarm di island"
        setAccessibilityLabel(all.isEmpty ? "Alarm, belum ada" : "Alarm " + all.map { "\($0.clock) \($0.label)" }.joined(separator: ", "))
        let r = BoardLayout.alarms, more = all.count - AlarmCard.rows, rows = all.prefix(more > 0 ? AlarmCard.rows - 1 : AlarmCard.rows)
        hang(r, lean: 0.012, "\(all)", fade: fade) { c in
            Hanging.sheet(r, "#F0E4C8", seed: 51, in: c)
            // a red head and blue lines, as on a card from a box
            let red = NSColor(hex: "#A8362B"), soft = NoteLook.ink.withAlphaComponent(0.6), x = r.minX + 11
            StickyPaper.words("ALARM", at: CGPoint(x: x, y: r.minY + 27), size: 14, color: red, font: Hanging.slab(14), in: c)
            Ink.stroke([CGPoint(x: r.minX + 5, y: r.minY + 35), CGPoint(x: r.maxX - 5, y: r.minY + 35)], width: 1.4, color: red.withAlphaComponent(0.7), seed: 2, in: c)
            let line = { (i: Int) in r.minY + 58 + CGFloat(i) * 24 }
            for i in 0..<AlarmCard.rows { Ink.stroke([CGPoint(x: r.minX + 6, y: line(i) + 6), CGPoint(x: r.maxX - 6, y: line(i) + 6)], width: 0.9, color: NSColor(hex: "#5C7590").withAlphaComponent(0.45), seed: i, in: c) }
            if all.isEmpty {
                StickyPaper.words("belum ada", at: CGPoint(x: x, y: line(0)), size: 14, color: soft, in: c)
                StickyPaper.words("klik untuk pasang", at: CGPoint(x: x, y: line(1)), size: 12.5, color: soft, in: c)
            }
            for (i, a) in rows.enumerated() {
                let w = StickyPaper.words(a.clock, at: CGPoint(x: x, y: line(i)), size: 16, weight: .heavy, color: a.timer ? NSColor(hex: "#94620B") : NoteLook.ink, in: c)
                StickyPaper.words(AlarmCard.short(a.label, r.maxX - 7 - x - w - 6, 12.5), at: CGPoint(x: x + w + 6, y: line(i)), size: 12.5, color: soft, in: c)
            }
            if more > 0 { StickyPaper.words("+\(more + 1) lagi", at: CGPoint(x: x, y: line(AlarmCard.rows - 1)), size: 13, color: soft, in: c) }
            Hanging.pin(CGPoint(x: r.midX, y: r.minY + 2), Theme.mustard, seed: 5, in: c)
        }
    }

    /// The words that fit, with … for the rest.
    static func short(_ s: String, _ width: CGFloat, _ size: CGFloat) -> String {
        let f = Ink.font(size), w = { (t: String) in NSAttributedString(string: t, attributes: [.font: f]).size().width }
        guard w(s) > width else { return s }
        var t = s
        while !t.isEmpty, w(t + "…") > width { t.removeLast() }
        return t.isEmpty ? "" : t.trimmingCharacters(in: .whitespaces) + "…"
    }
}

/// This month, today in a red ring and the days before it crossed out.
final class MonthSheet: Hanging {
    override func press(_ e: NSEvent?) { if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") { NSWorkspace.shared.openApplication(at: u, configuration: .init()) } }

    func show(_ today: Date, fade: Double) {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = Calendar.current.firstWeekday
        let m = Month(today, cal), r = BoardLayout.month
        toolTip = "Buka Kalender"
        setAccessibilityLabel("\(m.title), hari ini tanggal \(m.today)")
        hang(r, lean: -0.008, "\(m)", fade: fade) { c in
            Hanging.sheet(r, "#EFE5CF", seed: 61, in: c)
            let head = CGRect(x: r.minX, y: r.minY, width: r.width, height: 32)
            c.setFillColor(NSColor(hex: "#A84537").cgColor); c.fill(head)
            Ink.box(r, width: 1.8, color: NoteLook.ink, seed: 61, over: 1.3, in: c)
            Ink.stroke([CGPoint(x: r.minX, y: head.maxY), CGPoint(x: r.maxX, y: head.maxY)], width: 1.6, color: NoteLook.ink, seed: 3, in: c)
            StickyPaper.words(m.title.uppercased(), at: CGPoint(x: r.midX, y: r.minY + 22), size: 14, color: NSColor(hex: "#F6EBD2"), side: .middle, font: Hanging.slab(14), in: c)
            let w = (r.width - 18) / 7, h = (r.height - 32 - 24) / CGFloat(m.weeks), top = r.minY + 32 + 19, red = NSColor(hex: "#A8362B")
            for (i, d) in m.days.enumerated() { StickyPaper.words(d, at: CGPoint(x: r.minX + 9 + w * (CGFloat(i) + 0.5), y: top - 4), size: 11, color: i == m.sunday ? red : NoteLook.ink.withAlphaComponent(0.55), side: .middle, in: c) }
            for d in 1...m.count {
                let k = m.lead + d - 1, x = r.minX + 9 + w * (CGFloat(k % 7) + 0.5), y = top + h * (CGFloat(k / 7) + 0.5)
                let past = d < m.today, col = k % 7 == m.sunday ? red : NoteLook.ink
                StickyPaper.words("\(d)", at: CGPoint(x: x, y: y + 4.6), size: 13, weight: d == m.today ? .heavy : .bold, color: past ? col.withAlphaComponent(0.5) : col, side: .middle, in: c)
                if past { Ink.stroke([CGPoint(x: x - 7, y: y + 4), CGPoint(x: x + 7, y: y - 4)], width: 1.2, color: NoteLook.ink.withAlphaComponent(0.42), seed: d, in: c) }
                if d == m.today { Ink.stroke(Ink.ellipse(CGRect(x: x - 12, y: y - 9.5, width: 24, height: 19), from: 0.4, to: 6.9), width: 2, color: Theme.mutedRed, seed: 5, in: c) }
            }
            for x in [r.minX + 40, r.maxX - 40] { Hanging.pin(CGPoint(x: x, y: r.minY + 4), Theme.teal, seed: Int(x), in: c) }
        }
    }
}
