import AppKit

// The board on the desktop. It lies just above Finder's icons and below every window; only the
// paper on it is solid, so a click beside the stickies goes to the desktop as ever. A click on a
// box ticks it, a click anywhere else on a sticky is for writing: the paper comes loose, straightens
// and grows, with the pens under it. Esc or a click elsewhere puts it back.
final class BoardController {
    let store: Stickies
    private let room: Room
    private(set) var grade: Grade
    private var panels: [CGDirectDisplayID: BoardPanel] = [:]
    private var running = false, words: DispatchWorkItem?
    /// What hangs beside them.
    var photos: Photos? { didSet { photos?.onChange = { [weak self] in self?.hangings() } } }
    var alarms: () -> [AlarmCard.Row] = { [] }
    var openAlarms: (() -> Void)?
    /// No more can be hung.
    var onFull: (() -> Void)?
    /// The rest of the notes, or this one, in the island.
    var openIsland: ((String?) -> Void)?

    init(store: Stickies, room: Room, grade: Grade) { self.store = store; self.room = room; self.grade = grade }

    func start() {
        guard !running else { return }
        running = true
        NotificationCenter.default.addObserver(self, selector: #selector(rebuild), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in self?.hangings() }
        rebuild()
    }

    /// The photos, the alarms or the day changed.
    func hangings() { panels.values.forEach { $0.view.hangings() } }

    @objc private func rebuild() {
        var here = Set<CGDirectDisplayID>()
        for screen in NSScreen.screens {
            guard let id = screen.displayID else { continue }
            here.insert(id)
            let p = panels[id] ?? BoardPanel(controller: self)
            panels[id] = p
            p.view.fit(screen, room, grade)
            p.orderFrontRegardless()
        }
        for (id, p) in panels where !here.contains(id) { p.view.stopWriting(); p.orderOut(nil); p.close(); panels[id] = nil }
    }

    /// The notes changed, here or in the island.
    func reload(onlyWords: Bool = false) {
        words?.cancel()
        guard onlyWords else { panels.values.forEach { $0.view.reload(animated: true) }; return }
        // while a note is typed in the island its sticky on the wall follows in a moment; written on the
        // board itself, it is put up again at the end
        let work = DispatchWorkItem { [weak self] in self?.panels.values.forEach { if $0.view.writing == nil { $0.view.reload(animated: true) } } }
        words = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    func light(_ g: Grade) { grade = g; panels.values.forEach { $0.view.light(g) } }

    var writing: Bool { panels.values.contains { $0.view.writing != nil } }
    func stopWriting() { panels.values.forEach { $0.view.stopWriting() } }

    private var main: BoardView? { (NSScreen.screens.first?.displayID).flatMap { panels[$0]?.view } ?? panels.values.first?.view }
    /// A new sticky, ready to be written on.
    func new() { main?.new() }
    func write(_ id: String) { main?.write(id) }

    /// For `guardia://status`.
    var debugState: [String: Any] {
        ["stickies": store.all.count, "windows": panels.count, "writing": writing,
         "places": main?.debugPlaces ?? [:], "window": (NSScreen.screens.first?.displayID).flatMap { panels[$0]?.windowNumber } ?? 0]
    }
}

final class BoardPanel: NSPanel, NSWindowDelegate {
    var acceptsKeys = false
    let view: BoardView
    override var canBecomeKey: Bool { acceptsKeys }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ r: NSRect, to screen: NSScreen?) -> NSRect { r }

    init(controller: BoardController) {
        view = BoardView(controller)
        super.init(contentRect: CGRect(x: 0, y: 0, width: 10, height: 10), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false; backgroundColor = .clear; hasShadow = false
        isReleasedWhenClosed = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        isMovable = false; hidesOnDeactivate = false; becomesKeyOnlyIfNeeded = false
        allowsToolTipsWhenApplicationIsInactive = true
        appearance = NSAppearance(named: .aqua)
        title = "Papan catatan"
        contentView = view
        view.panel = self
        delegate = self
    }
    func windowDidResignKey(_ n: Notification) { view.stopWriting(keysGone: true) }
}

/// Something of paper on the board: a place in the room and a picture printed for it.
class Printed: NSView {
    unowned let board: BoardView
    let art = CALayer()
    /// Where it is in the room, its shadow included.
    private(set) var place = CGRect.zero
    private var printed = ""
    var lean: CGFloat = 0 { didSet { if lean != oldValue { pose() } } }
    var lifted = false { didSet { if lifted != oldValue { layer?.zPosition = lifted ? 10 : 0; pose() } } }

    init(_ b: BoardView) {
        board = b
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        layer?.addSublayer(art)
        layer?.masksToBounds = false
        art.contentsGravity = .resize
    }
    required init?(coder: NSCoder) { fatalError("not from a nib") }
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func pose() { art.setAffineTransform(CGAffineTransform(rotationAngle: lean).scaledBy(x: lifted ? 1.04 : 1, y: lifted ? 1.04 : 1)) }

    func put(_ r: CGRect, animated: Bool) {
        place = r
        let f = board.local(r)
        if animated, frame.size == f.size, frame.origin != f.origin, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            NSAnimationContext.runAnimationGroup { $0.duration = 0.24; $0.timingFunction = CAMediaTimingFunction(name: .easeOut); animator().setFrameOrigin(f.origin) }
        } else if frame != f { frame = f }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        art.bounds = CGRect(origin: .zero, size: f.size)
        art.position = CGPoint(x: f.width / 2, y: f.height / 2)
        CATransaction.commit()
    }

    /// Prints it again when `key` says that something about it changed.
    func print(_ key: String, fade: Double = 0, _ make: () -> CGImage?) {
        let key = "\(board.grade.mood.name) \(board.scale) \(key)"
        guard key != printed else { return }
        printed = key
        CATransaction.begin(); CATransaction.setDisableActions(true)
        art.contents = make()
        if fade > 0 { let t = CATransition(); t.type = .fade; t.duration = fade; art.add(t, forKey: "light") }
        CATransaction.commit()
    }
    func draw(_ key: String, fade: Double = 0, _ make: (CGContext) -> Void) { print(key, fade: fade) { board.grade.picture(place, scale: board.scale, make) } }

    /// A place in the room under the pointer.
    func spot(_ e: NSEvent) -> CGPoint { board.room(board.convert(e.locationInWindow, from: nil)) }
}

/// A sticky on the board.
final class StickyView: Printed {
    private(set) var sticky: Stickies.Sticky, paper: StickyPaper
    private let cross = CALayer()
    private var down: CGPoint?, held = false, area: NSTrackingArea?

    init(_ b: BoardView, _ s: Stickies.Sticky) {
        sticky = s; paper = StickyPaper(s, size: CGSize(width: 100, height: 100))
        super.init(b)
        cross.opacity = 0
        layer?.addSublayer(cross)
        setAccessibilityElement(true); setAccessibilityRole(.button)
    }

    required init?(coder: NSCoder) { fatalError("not from a nib") }

    /// The paper itself, in the room.
    var sheet: CGRect { place.insetBy(dx: StickyPaper.margin, dy: StickyPaper.margin) }

    func show(_ s: Stickies.Sticky, _ p: BoardLayout.Place, animated: Bool, fade: Double = 0) {
        if s != sticky || p.frame.size != paper.size { sticky = s; paper = StickyPaper(s, size: p.frame.size) }
        setAccessibilityLabel("Sticky " + s.name)
        // on the way to another place it keeps the light of the last one
        if held { print(key(sheet), fade: fade) { picture(at: sheet.origin) }; return }
        put(p.frame.insetBy(dx: -StickyPaper.margin, dy: -StickyPaper.margin), animated: animated)
        lean = p.angle
        print(key(p.frame), fade: fade) { picture(at: p.frame.origin) }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let r = CGRect(x: sheet.maxX - 21, y: sheet.minY + 5, width: 16, height: 16)
        cross.frame = CGRect(x: (r.minX - place.minX) * board.k, y: (r.minY - place.minY) * board.k, width: 16 * board.k, height: 16 * board.k)
        cross.contents = board.grade.picture(r, scale: board.scale) { c in
            for (n, l) in [[CGPoint(x: r.minX + 3, y: r.minY + 3), CGPoint(x: r.maxX - 3, y: r.maxY - 3)], [CGPoint(x: r.maxX - 3, y: r.minY + 3), CGPoint(x: r.minX + 3, y: r.maxY - 3)]].enumerated() {
                Ink.stroke(l, width: 2.2, color: NoteLook.ink, seed: n, in: c)
            }
        }
        CATransaction.commit()
    }
    private func key(_ r: CGRect) -> String { "\(sticky.colour) \(paper.size) \(held ? "" : "\(r.origin)") \(sticky.text)" }
    private func picture(at p: CGPoint) -> CGImage? { paper.picture(board.grade, at: p, scale: board.scale) }

    // ------------------------------------------------------------------ the pointer
    override func hitTest(_ p: NSPoint) -> NSView? { !isHidden && board.local(sheet).contains(p) ? self : nil }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        let t = NSTrackingArea(rect: bounds.insetBy(dx: StickyPaper.margin * board.k, dy: StickyPaper.margin * board.k), options: [.mouseEnteredAndExited, .activeAlways], owner: self)
        addTrackingArea(t); area = t
    }
    override func mouseEntered(with e: NSEvent) { cross.opacity = 0.75 }
    override func mouseExited(with e: NSEvent) { cross.opacity = 0 }

    override func mouseDown(with e: NSEvent) { down = spot(e) }
    override func mouseDragged(with e: NSEvent) {
        guard let d = down else { return }
        let p = spot(e)
        if !held {
            guard hypot(p.x - d.x, p.y - d.y) > 4 else { return }
            board.stopWriting()
            held = true; lifted = true; cross.opacity = 0
            board.held = self
        }
        put(place.offsetBy(dx: p.x - d.x, dy: p.y - d.y), animated: false)
        down = p
        board.pass(self)
    }
    override func mouseUp(with e: NSEvent) {
        defer { down = nil }
        if held { held = false; lifted = false; board.held = nil; board.reload(animated: true); return }
        guard down != nil else { return }
        let r = spot(e), p = CGPoint(x: r.x - sheet.minX, y: r.y - sheet.minY)
        if p.x > paper.size.width - 24, p.y < 24 { board.discard(sticky.id); return }
        // a finger's width around the box, and its whole height
        if let b = paper.boxes.first(where: { $0.rect.insetBy(dx: -8, dy: -7).contains(p) }) { board.store.tick(sticky.id, line: b.line); return }
        board.write(sticky.id, at: paper.index(at: p))
    }
    override func rightMouseDown(with e: NSEvent) {
        let id = sticky.id, m = NSMenu()
        m.addItem(MenuItem("Tulis") { [weak board] in board?.write(id) })
        let c = NSMenuItem(title: "Warna kertas", action: nil, keyEquivalent: ""), sub = NSMenu()
        for name in Stickies.colours {
            let i = MenuItem(name.capitalizedFirst) { [weak board] in board?.store.set(id, colour: name) }
            i.state = name == sticky.colour ? .on : .off
            sub.addItem(i)
        }
        c.submenu = sub
        m.addItem(c)
        m.addItem(.separator())
        m.addItem(MenuItem("Buang") { [weak board] in board?.discard(id) })
        m.popUp(positioning: nil, at: convert(e.locationInWindow, from: nil), in: self)
    }
    override func accessibilityPerformPress() -> Bool { board.write(sticky.id); return true }
}

/// Something to press on the board, drawn by hand.
final class InkButton: Printed {
    var act: () -> Void = {}
    private var area: NSTrackingArea?
    init(_ b: BoardView, _ name: String) { super.init(b); art.opacity = 0.62; setAccessibilityElement(true); setAccessibilityRole(.button); setAccessibilityLabel(name); toolTip = name }
    required init?(coder: NSCoder) { fatalError("not from a nib") }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        let t = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(t); area = t
    }
    override func mouseEntered(with e: NSEvent) { art.opacity = 1 }
    override func mouseExited(with e: NSEvent) { art.opacity = 0.62 }
    override func mouseDown(with e: NSEvent) {}
    override func mouseUp(with e: NSEvent) { if bounds.contains(convert(e.locationInWindow, from: nil)) { act() } }
    override func accessibilityPerformPress() -> Bool { act(); return true }
}

final class BoardView: NSView {
    /// What the window covers, in the room: the board and a little around it.
    static let area = CGRect(x: 58, y: 56, width: 866, height: 590)
    /// Where a sticky that is written on may be: inside the frame.
    static let inside = CGRect(x: 93, y: 96, width: 796, height: 514)

    unowned let controller: BoardController
    weak var panel: BoardPanel?
    var store: Stickies { controller.store }
    private(set) var grade: Grade
    private(set) var k: CGFloat = 1
    var scale: CGFloat { k * (panel?.backingScaleFactor ?? 2) }
    private var views: [String: StickyView] = [:]
    private var plan = BoardLayout.Plan()
    weak var held: StickyView?
    private(set) var writing: Writer?

    private var more: InkButton!, hint: InkButton!, undo: InkButton!
    private var photos: [PhotoView] = [], alarms: AlarmCard!, month: MonthSheet!
    private var undoWork: DispatchWorkItem?

    init(_ c: BoardController) {
        controller = c
        grade = c.grade
        super.init(frame: .zero)
        wantsLayer = true
        photos = (0..<Photos.count).map { PhotoView(self, slot: $0) }
        alarms = AlarmCard(self, "Alarm"); month = MonthSheet(self, "Kalender")
        for v in photos + [alarms!, month!] { addSubview(v) }
        hint = InkButton(self, "Sticky baru"); hint.act = { [weak self] in self?.new() }
        more = InkButton(self, "Buka semua catatan di island"); more.act = { [weak self] in self?.controller.openIsland?(nil) }
        undo = InkButton(self, "Urungkan"); undo.act = { [weak self] in self?.store.putBack(); self?.hideUndo() }
        for b in [hint!, more!, undo!] { addSubview(b) }
        undo.isHidden = true
    }
    required init?(coder: NSCoder) { fatalError("not from a nib") }
    override var isFlipped: Bool { true }

    // ------------------------------------------------------------------ the room and the screen
    func local(_ r: CGRect) -> CGRect { CGRect(x: (r.minX - BoardView.area.minX) * k, y: (r.minY - BoardView.area.minY) * k, width: r.width * k, height: r.height * k) }
    func room(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x / k + BoardView.area.minX, y: p.y / k + BoardView.area.minY) }

    func fit(_ screen: NSScreen, _ room: Room, _ g: Grade) {
        let f = RoomFit(screen.frame.size, room.geometry), r = f.onScreen(BoardView.area)
        k = f.k; grade = g
        let at = CGRect(x: screen.frame.minX + r.minX, y: screen.frame.maxY - r.maxY, width: r.width, height: r.height)
        if let p = panel, p.frame != at { p.setFrame(at, display: true) }
        stopWriting()
        reload(animated: false)
    }

    func light(_ g: Grade) {
        grade = g
        reload(animated: false, fade: 5)
        writing?.light()
    }

    // ------------------------------------------------------------------ putting it all up
    func reload(animated: Bool, fade: Double = 0) {
        plan = BoardLayout.plan(store.all.map(\.id), more: !store.full) { id, w in store[id].map { StickyPaper.height($0, width: w) } ?? 0 }
        var up = Set<String>()
        for p in plan.places {
            guard let n = store[p.id] else { continue }
            up.insert(p.id)
            let known = views[p.id] != nil, v = views[p.id] ?? StickyView(self, n)
            if !known { views[p.id] = v; addSubview(v, positioned: .below, relativeTo: undo) }
            v.show(n, p, animated: animated && known, fade: fade)
            v.isHidden = writing?.id == p.id
        }
        for (id, v) in views where !up.contains(id) { v.removeFromSuperview(); views[id] = nil }
        furniture(fade)
    }

    private func furniture(_ fade: Double) {
        let n = plan.more
        more.isHidden = n == 0
        if n > 0 {
            let r = CGRect(x: 540, y: 85, width: 72, height: 25)
            more.put(r, animated: false)
            more.draw("more \(n)", fade: fade) { x in
                let i = r.insetBy(dx: 3, dy: 3)
                x.setFillColor(NSColor(hex: "#F0E4C8").cgColor); x.fill(i)
                Ink.box(i, width: 1.4, color: NoteLook.ink, seed: n, over: 1, in: x)
                StickyPaper.words("+\(n) lagi", at: CGPoint(x: i.midX, y: i.midY + 4.6), size: 13, side: .middle, in: x)
            }
        }
        hint.isHidden = plan.next == nil || writing != nil
        if let r = plan.next {
            let first = store.all.isEmpty
            hint.put(r, animated: false)
            hint.draw("hint \(r) \(first)", fade: fade) { x in
                let i = r.insetBy(dx: 3, dy: 3)
                x.setFillColor(NSColor(hex: "#F0E4C8", alpha: 0.22).cgColor); x.fill(i)
                for e in [[CGPoint(x: i.minX, y: i.minY), CGPoint(x: i.maxX, y: i.minY)], [CGPoint(x: i.maxX, y: i.minY), CGPoint(x: i.maxX, y: i.maxY)],
                          [CGPoint(x: i.maxX, y: i.maxY), CGPoint(x: i.minX, y: i.maxY)], [CGPoint(x: i.minX, y: i.maxY), CGPoint(x: i.minX, y: i.minY)]] {
                    let d = hypot(e[1].x - e[0].x, e[1].y - e[0].y), n = max(2, Int(d / 15))
                    for j in 0..<n {
                        let a = (CGFloat(j) + 0.12) / CGFloat(n), z = (CGFloat(j) + 0.68) / CGFloat(n)
                        Ink.stroke([CGPoint(x: e[0].x + (e[1].x - e[0].x) * a, y: e[0].y + (e[1].y - e[0].y) * a), CGPoint(x: e[0].x + (e[1].x - e[0].x) * z, y: e[0].y + (e[1].y - e[0].y) * z)],
                                   width: 1.7, color: NoteLook.ink.withAlphaComponent(0.7), seed: j, taper: 0.3, in: x)
                    }
                }
                StickyPaper.words(first ? "klik untuk menulis" : "+ sticky baru", at: CGPoint(x: r.midX, y: r.midY + 5.5), size: first ? 16 : 15, side: .middle, in: x)
            }
        }
        for v in photos { v.show(controller.photos, fade: fade) }
        alarms.show(controller.alarms(), fade: fade)
        month.show(Date(), fade: fade)
    }
    /// The photos, the alarms or the day changed: only that is printed again.
    func hangings() { furniture(0) }

    // ------------------------------------------------------------------ changing it
    /// A held sticky over another place: the rest makes way.
    func pass(_ v: StickyView) {
        let same = plan.places
        guard let to = BoardLayout.slot(CGPoint(x: v.sheet.midX, y: v.sheet.midY), in: same), let from = same.firstIndex(where: { $0.id == v.sticky.id }), to != from else { return }
        store.move(v.sticky.id, to: to)
    }

    func new() {
        stopWriting()
        guard !store.full else { controller.onFull?(); return }
        let s = store.add()
        if plan[s.id] != nil { write(s.id) } else { controller.openIsland?(s.id) }
    }

    func discard(_ id: String) {
        if writing?.id == id { leave() }
        let blank = store[id]?.blank ?? true
        store.remove(id)
        if !blank { showUndo() }
    }

    private func showUndo() {
        undoWork?.cancel()
        let r = CGRect(x: 255, y: 584, width: 202, height: 34)
        undo.put(r, animated: false)
        undo.draw("undo") { x in
            let i = r.insetBy(dx: 5, dy: 5)
            x.setFillColor(NSColor(srgbRed: 0.18, green: 0.16, blue: 0.26, alpha: 0.3).cgColor); x.fill(i.offsetBy(dx: 3, dy: 3))
            x.setFillColor(NSColor(hex: "#F0E4C8").cgColor); x.fill(i)
            Ink.box(i, width: 1.6, color: NoteLook.ink, seed: 8, in: x)
            let w = StickyPaper.words("dibuang ·", at: CGPoint(x: i.minX + 14, y: i.midY + 5), size: 15, color: NoteLook.ink.withAlphaComponent(0.65), in: x)
            let u = StickyPaper.words("urungkan", at: CGPoint(x: i.minX + 20 + w, y: i.midY + 5), size: 15, weight: .heavy, in: x)
            Ink.stroke([CGPoint(x: i.minX + 20 + w, y: i.midY + 9), CGPoint(x: i.minX + 20 + w + u, y: i.midY + 8.5)], width: 1.6, color: Theme.terracotta, in: x)
        }
        undo.art.opacity = 1
        undo.isHidden = false
        let work = DispatchWorkItem { [weak self] in self?.hideUndo() }
        undoWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: work)
    }
    private func hideUndo() { undoWork?.cancel(); undo.isHidden = true }

    // ------------------------------------------------------------------ writing
    func write(_ id: String, at letter: Int? = nil) {
        guard writing?.id != id, let s = store[id], let p = plan[id] else { return }
        stopWriting()
        hideUndo()
        let w = Writer(self, s, from: p.frame)
        writing = w
        views[id]?.isHidden = true
        hint.isHidden = true
        panel?.acceptsKeys = true
        panel?.makeKeyAndOrderFront(nil)
        w.begin(letter)
    }

    /// Back on the board. `keysGone`: something else already has the keyboard.
    func stopWriting(keysGone: Bool = false) {
        guard let w = writing else { return }
        let id = w.id, was = w.was
        store.set(id, text: w.text)
        leave(keysGone: keysGone)
        let had = !Stickies.Sticky(id: id, colour: "", text: was).blank, blank = store[id]?.blank ?? false
        store.close(id, was: was)
        if blank && had { showUndo() }
        reload(animated: false)
    }
    private func leave(keysGone: Bool = false) {
        guard let w = writing else { return }
        writing = nil
        w.end()
        guard let panel else { return }
        panel.acceptsKeys = false
        // off and on again gives the keyboard back to the app that had it
        if !keysGone, panel.isKeyWindow { panel.orderOut(nil); panel.orderFrontRegardless() }
    }

    /// Everything on it, for `--snapshot`: the picture, its place in the room, how it leans.
    var pictures: [(CGImage?, CGRect, CGFloat)] {
        subviews.compactMap { $0 as? Printed }.filter { !$0.isHidden }.map { ($0.art.contents.map { $0 as! CGImage }, $0.place, $0.lean) }
    }
    var debugPlaces: [String: Any] { Dictionary(uniqueKeysWithValues: views.map { ($0.key, ["paper": NSStringFromRect($0.value.sheet), "boxes": $0.value.paper.boxes.count, "hidden": $0.value.paper.hidden]) }) }
}
