import SwiftUI

// The "dynamic island" for a notch-less Mac: black, hanging just under the top edge. Folded, it
// shows the time with at most two things that are going on. Opened (a click, ⌘Space) it is the one
// place for everything: apps, files, commands, the drawer, notes. It also rings alarms.
// The views are SwiftUI (IslandRoot); this is the panel, the keyboard, the pointer and the order
// of things.
final class IslandController: NSObject, NSWindowDelegate, NSTextFieldDelegate {
    /// The largest the island gets, with room for its shadow.
    static let stage = CGSize(width: 760, height: 580)

    let state = IslandState()
    let panel: IslandPanel
    private let host = IslandHost(frame: CGRect(x: 0, y: 0, width: 120, height: 60))
    private var hosting: IslandHosting!
    private let field = NSTextField()
    private let noteScroll = NSScrollView()
    private let noteView = NoteTextView(width: IslandState.noteText.width)
    let rowViews = NSMapTable<NSNumber, NSView>.strongToWeakObjects()

    var notes: Stickies?
    /// The sticky that is open, and what was on it then.
    private var note: (id: String, was: String)?
    var shelf: Shelf?
    var timer: FocusTimer?
    var launcher: Launcher?
    var chess: Chess?
    var transcript: Transcript?
    var nowPlaying: NowPlaying.Track? { didSet { refresh() } }
    var power = Power.read() { didSet { if power != oldValue { refresh() } } }
    var focusOn = false { didSet { if focusOn != oldValue { refresh() } } }
    var onMenu: (() -> Void)?
    var actions: (prev: () -> Void, play: () -> Void, next: () -> Void) = ({}, {}, {})

    private(set) var running = false
    private(set) var searching = false
    private(set) var editingNotes = false
    /// The page of another app that is open.
    private(set) var tool: IslandState.Page?
    var isOpen: Bool { searching || editingNotes || tool != nil }
    private(set) var dropping = 0
    private(set) var ringing: (title: String, subtitle: String, action: (label: String, run: () -> Void)?, dismiss: () -> Void)?
    private var dragging = false
    private var hover = false
    private var peek = false
    private var toastUntil: Date?
    private var toastOpens = false
    private var foldWork: DispatchWorkItem?
    private var shrinkWork: DispatchWorkItem?
    private var noticeWork: DispatchWorkItem?
    private var goneWork: DispatchWorkItem?
    private var tick: Timer?
    private var keyMonitor: Any?
    private var observing = false
    private let dragSource = IslandDrag()
    private(set) var lastResultsMs = 0.0

    override init() {
        panel = IslandPanel(contentRect: host.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.appearance = NSAppearance(named: .darkAqua)
        super.init()
        panel.delegate = self
        host.controller = self
        hosting = IslandHosting(rootView: IslandRoot(s: state, c: self))
        hosting.controller = self
        hosting.sizingOptions = []
        hosting.frame = host.stage.bounds
        host.stage.addSubview(hosting)
        buildField()
        buildNotes()
        panel.contentView = host
    }

    private func buildField() {
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.textColor = UI.nsText
        field.delegate = self
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.isHidden = true
        field.setAccessibilityLabel("Cari")
        host.stage.addSubview(field)
    }

    /// The notes page: the text of the open sticky.
    private func buildNotes() {
        let box = IslandState.noteText
        noteScroll.drawsBackground = false
        noteScroll.hasVerticalScroller = true
        noteScroll.scrollerStyle = .overlay
        noteScroll.borderType = .noBorder
        noteScroll.isHidden = true
        noteScroll.documentView = noteView
        noteScroll.frame = box.offsetBy(dx: (IslandController.stage.width - IslandState.width) / 2, dy: IslandState.gap(of: .notes))
        noteView.textContainerInset = NSSize(width: 0, height: 6)
        noteView.minSize = NSSize(width: 0, height: box.height)
        noteView.setFrameSize(NSSize(width: box.width, height: box.height))
        noteView.look = .island
        noteView.setAccessibilityLabel("Isi catatan")
        noteView.onText = { [weak self] t in guard let self, let n = self.note else { return }; self.notes?.set(n.id, text: t) }
        noteView.onPens = { [weak self] p in self?.put(\.noteTags, p) }
        host.stage.addSubview(noteScroll)
    }

    // ------------------------------------------------------------------ on and off
    func start() {
        guard !running else { return }
        running = true
        countShelf()
        refresh(animated: false)
        panel.orderFrontRegardless()
        if !observing {
            observing = true
            NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in self?.refresh(animated: false) }
        }
        tick = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.onTick() }
        tick?.tolerance = 0.03
    }

    func stop() {
        guard running else { return }
        running = false
        close()
        tick?.invalidate(); tick = nil
        panel.orderOut(nil)
    }

    // ------------------------------------------------------------------ in front or behind
    // When a window covers the top centre (a maximised app, or one in full screen), the quiet
    // island steps behind it; anything worth seeing (a new song, a toast, an alarm) brings it
    // forward, and so does pushing the pointer against the top edge near the middle, or ⌘Space.
    private let frontLevel = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)
    private let backLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    private func updateLevel() {
        let wantsFront = hover || state.page != .status || toastUntil != nil || revealUntil != nil
        var covered = false
        if !wantsFront, let screen = NSScreen.main,
           let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] {
            let zone = CGRect(x: screen.frame.midX - 120, y: 0, width: 240, height: 40) // CG coords: origin top-left
            let me = ProcessInfo.processInfo.processIdentifier
            for w in list {
                guard (w[kCGWindowLayer as String] as? Int) == 0, (w[kCGWindowOwnerPID as String] as? Int32) != me,
                      let b = w[kCGWindowBounds as String] as? [String: CGFloat] else { continue }
                let r = CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0)
                if r.intersects(zone) && r.width > 200 { covered = true; break }
            }
        }
        let level = covered ? backLevel : frontLevel
        if panel.level != level { panel.level = level }
    }

    // the pointer against the top edge, near the middle: out it comes, until the pointer leaves
    private var revealUntil: Date?
    private func checkEdge() {
        guard let screen = NSScreen.main else { return }
        let m = NSEvent.mouseLocation
        let atEdge = m.y >= screen.frame.maxY - 2 && abs(m.x - screen.frame.midX) < 180
        let onIsland = revealUntil != nil && islandRect().insetBy(dx: -24, dy: -24).contains(m)
        if atEdge || onIsland {
            let first = revealUntil == nil
            revealUntil = Date().addingTimeInterval(0.6)
            if first { updateLevel() }
        } else if let until = revealUntil, Date() > until {
            revealUntil = nil
            updateLevel()
        }
    }

    private var ticks = 0
    private func onTick() {
        ticks += 1
        checkEdge()
        if let until = toastUntil, Date() > until { toastUntil = nil; refresh() }
        // a pointer that left without a word (another window came over it)
        if hover, foldWork == nil { pointerMoved() }
        guard ticks % 10 == 0 else { return }
        updateLevel()
        if ticks % 600 == 0 { countShelf() }
        refresh() // the minute, a running timer, the position in a song; nothing else changes
    }

    // ------------------------------------------------------------------ what is shown
    private func page() -> IslandState.Page {
        if dragging { return .dragging }
        if dropping > 0 { return .drop }
        if editingNotes { return .notes }
        if let tool { return tool }
        if searching { return launcher?.list == .root && !state.typed ? .home : .list }
        if ringing != nil { return .ring }
        if toastUntil != nil, toastOpens { return .toast }
        if hover, recording != nil { return .recording }
        if hover, timer?.running == true { return .timer }
        if hover || peek, nowPlaying != nil { return .music }
        return .status
    }

    private static let hhmm: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH.mm"; return f }()

    private var recording: IslandState.Recording? {
        guard let s = transcript?.now.state, let t = s.seconds() else { return nil }
        return .init(clock: Launcher.clock(t.rounded(.down)), source: TranscriptText.source(s), lacks: s.lacks)
    }

    /// The folded island: what is going on, and the time.
    private func pill() -> [IslandState.Part] {
        if toastUntil != nil, !toastOpens { return [.symbol(state.toast.symbol, state.toast.tint), .text(state.toast.text, .text, max: 330)] }
        let time = IslandState.Part.text(IslandController.hhmm.string(from: Date()), .text, max: 60)
        // the two that matter most, one on each side of the time; of a second song only its cover
        var going: [[IslandState.Part]] = []
        if let r = recording { going.append([.dot(r.lacks ? .orange : .red), .text(r.clock, r.lacks ? .orange : .red, max: 80)]) }
        if let t = timer, t.running { going.append([.symbol(t.kind == .focus ? "moon.fill" : "timer", .orange), .text(Launcher.clock(t.remaining), .orange, max: 80)]) }
        // like the transcript: while it only waits for its button there is nothing to tell
        if let c = chess?.now, c.phase == .on, c.state.phase != .off {
            going.append([.symbol("checkerboard.rectangle", ChessText.status(c.state).1)] + (ChessText.score(c.state).map { [.text($0, .text, max: 60)] } ?? []))
        }
        var out: [IslandState.Part]
        if let s = nowPlaying, going.count < 2 {
            out = going.isEmpty ? [.cover(s.cover), time, .text(s.title, .soft, max: 170)] : going[0] + [time, .cover(s.cover)]
        } else { out = (going.first ?? []) + [time] + (going.count > 1 ? going[1] : []) }
        if focusOn, timer?.running != true { out.append(.symbol("moon.fill", .green)) }
        if state.inShelf > 0 { out += [.symbol("tray.full.fill", .soft), .text("\(state.inShelf)", .text, max: 30)] }
        if power.percent <= 20 && !power.onAC { out += [.symbol("battery.25percent", .red), .text("\(power.percent)%", .red, max: 40)] }
        return out
    }

    private func put<V: Equatable>(_ key: ReferenceWritableKeyPath<IslandState, V>, _ v: V) { if state[keyPath: key] != v { state[keyPath: key] = v } }

    /// Looks into Laci: it resolves a bookmark per file, so only when something happened there.
    private func countShelf() { put(\.inShelf, shelf?.count ?? 0) }

    /// Brings the island up to date with everything; only what changed is drawn again.
    func refresh(animated: Bool = true) {
        let animated = animated && !IslandRoot.still
        put(\.dropping, dropping > 0 ? dropping : state.dropping)
        put(\.focusOn, focusOn)
        put(\.chess, chess?.now ?? .init())
        put(\.transcript, transcript?.now ?? .init())
        put(\.recording, recording)
        put(\.song, nowPlaying.map { .init(title: $0.title, artist: $0.artist, playing: $0.playing, duration: $0.duration, cover: $0.cover) })
        put(\.countdown, timer.flatMap { t in t.running ? .init(clock: Launcher.clock(t.remaining), name: t.name, part: (1 - max(0, t.remaining) / max(1, t.total)), focus: t.kind == .focus) : nil })
        if let r = ringing { put(\.ringing, .init(title: r.title, subtitle: r.subtitle, action: r.action?.label.capitalizedFirst)) }
        let next = page()
        if next == .music, let t = nowPlaying { put(\.position, t.currentPosition.rounded(.down)) }
        let parts = pill(), size: CGSize
        if next == .status, state.pill != parts {
            let old = state.pill
            state.pill = parts
            size = state.size(of: next, hover: hover)
            // the clock ticking on is no reason to spring
            if state.page == .status, old.count == parts.count, abs(state.size.width - size.width) < 3 { state.size = size }
        } else { size = state.size(of: next, hover: hover) }

        let changes = state.page != next || state.size != size
        reach(for: next, size: size, animated: animated && changes)
        if changes {
            let apply = { [state] in
                state.page = next; state.size = size
                state.gap = IslandState.gap(of: next); state.radius = state.radius(of: next)
            }
            if animated { withAnimation(UI.morph, apply) } else { var t = Transaction(); t.disablesAnimations = true; withTransaction(t, apply) }
        }
        chess?.hold = next.open
        transcript?.hold = next == .transcript
        updateLevel()
    }

    /// Where the island is on the screen, with the strip above it.
    private func islandRect() -> CGRect {
        guard let f = NSScreen.main?.frame else { return .zero }
        let s = state.size, h = s.height + state.gap
        return CGRect(x: f.midX - s.width / 2, y: f.maxY - h, width: s.width, height: h)
    }

    /// The panel grows at once to hold what is coming, and shrinks once the island has.
    private func reach(for page: IslandState.Page, size: CGSize, animated: Bool) {
        guard let screen = NSScreen.main?.frame else { return }
        func frame(_ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: (screen.midX - w / 2).rounded(), y: screen.maxY - h, width: w, height: h) }
        let pad = IslandState.pad(of: page)
        let want = CGSize(width: (min(IslandController.stage.width, size.width + pad * 2) / 2).rounded(.up) * 2, height: min(IslandController.stage.height, size.height + IslandState.gap(of: page) + pad))
        shrinkWork?.cancel()
        let end = frame(want.width, want.height)
        let now = animated ? frame(max(want.width, panel.frame.width), max(want.height, panel.frame.height)) : end
        if panel.frame != now { panel.setFrame(now, display: true) }
        guard now != end else { return }
        let work = DispatchWorkItem { [weak self] in self?.panel.setFrame(end, display: true) }
        shrinkWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + UI.settled, execute: work)
    }

    // ------------------------------------------------------------------ the pointer
    func pointerMoved() { setHover(islandRect().insetBy(dx: -3, dy: -3).contains(NSEvent.mouseLocation)) }

    func setHover(_ h: Bool) {
        if h {
            foldWork?.cancel(); foldWork = nil
            if !hover { hover = true; refresh() }
        } else if hover, foldWork == nil {
            let work = DispatchWorkItem { [weak self] in self?.foldWork = nil; self?.hover = false; self?.refresh() }
            foldWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
        }
    }

    /// A click on the island itself, not on a button.
    func clicked() {
        guard !isOpen, ringing == nil, !dragging else { return }
        openSearch()
    }

    // ------------------------------------------------------------------ toasts, songs, ringing
    func showToast(icon: String, text: String, seconds: Double = 3.2, expand: Bool = false) {
        let looks: [String: (String, Tint)] = ["plug": ("bolt.fill", .green), "low": ("battery.25percent", .red), "bell": ("bell.fill", .orange), "cat": ("cat.fill", .text),
                                               "tray": ("tray.full.fill", .text), "note": ("note.text", .text), "copy": ("doc.on.doc.fill", .text), "key": ("keyboard.fill", .text), "chess": ("checkerboard.rectangle", .orange), "transcript": ("captions.bubble.fill", .orange)]
        let look = looks[icon] ?? ("sparkle", .text)
        state.toast = (look.0, look.1, text)
        toastOpens = expand
        toastUntil = Date().addingTimeInterval(seconds)
        refresh()
    }

    func endToast() { toastUntil = nil; refresh() }

    func trackChanged() {
        // a new song: open up for a moment so it registers, then fold back
        guard nowPlaying != nil, !hover, !isOpen else { refresh(); return }
        peek = true
        refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in self?.peek = false; self?.refresh() }
    }

    func ring(title: String, subtitle: String, action: (label: String, run: () -> Void)?, dismiss: @escaping () -> Void) {
        close()
        ringing = (title, subtitle, action, dismiss)
        refresh()
    }
    func endRing() { ringing = nil; refresh() }

    // ------------------------------------------------------------------ open and closed
    /// Opens the island, with `text` already typed when there is one.
    func openSearch(_ text: String = "", list: Launcher.List = .root) {
        guard !searching, let launcher else { return }
        leaveNotes(); tool = nil
        countShelf()
        FileActions.forgetIcons()
        searching = true
        launcher.enter(list)
        field.stringValue = text
        updateResults(reset: true)
        takeKeys(field)
        field.currentEditor()?.moveToEndOfDocument(nil)
        (field.currentEditor() as? NSTextView)?.insertionPointColor = UI.nsBlue
    }

    func closeSearch() {
        guard searching else { return }
        leaveSearch()
        giveKeysBack()
        refresh()
    }

    /// Whatever is open.
    func close() { closeSearch(); closeNotes(); closeTool() }

    // off one page and on to the other: the keyboard stays
    private func leaveSearch() {
        guard searching else { return }
        searching = false
        state.typed = false
        field.isHidden = true
        launcher?.enter(.root)
    }
    private func leaveNotes() {
        guard editingNotes else { return }
        editingNotes = false
        shut()
        noteScroll.isHidden = true
    }

    /// One step back: a new folder's name → the VS Code list → the home page → closed.
    func back() {
        if editingNotes || tool != nil { openSearch(); return }
        guard searching, let l = launcher else { return }
        if l.list != .root { l.enter(l.list == .newFolder ? .code : .root); field.stringValue = ""; updateResults(reset: true); focusField() } else { closeSearch() }
    }

    /// For the text field, the notes, or a page without either.
    private func takeKeys(_ view: NSView?) {
        panel.acceptsKeys = true
        panel.level = frontLevel
        panel.makeKeyAndOrderFront(nil)
        if view == nil { panel.makeFirstResponder(nil) }
        if let view {
            let fades: NSView = view === noteView ? noteScroll : view
            view.isHidden = false; fades.isHidden = false
            panel.makeFirstResponder(view)
            fades.alphaValue = 0
            NSAnimationContext.runAnimationGroup { $0.duration = 0.18; fades.animator().alphaValue = 1 }
        }
        if keyMonitor == nil { keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in self?.pressed(e) == true ? nil : e } }
    }

    /// Hands the keyboard back to the app you were in.
    private func giveKeysBack() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        panel.acceptsKeys = false
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        panel.orderFrontRegardless()
    }

    func windowDidResignKey(_ notification: Notification) {
        if dragging { return }
        close()
    }

    private func focusField() { panel.makeFirstResponder(field); field.currentEditor()?.moveToEndOfDocument(nil); (field.currentEditor() as? NSTextView)?.insertionPointColor = UI.nsBlue }

    // ------------------------------------------------------------------ results
    func updateResults(reset: Bool = false) {
        guard let launcher else { return }
        let typed = !field.stringValue.isEmpty
        put(\.typed, typed)
        put(\.crumb, launcher.crumb)
        put(\.placeholder, launcher.placeholder)
        put(\.empty, launcher.empty)
        // the field starts after the list's name; smaller there, so a long name leaves room
        let x = (IslandController.stage.width - IslandState.width) / 2, fx = SearchPage.fieldX(launcher.crumb)
        let font = NSFont.systemFont(ofSize: launcher.crumb == nil ? 20 : 16), h: CGFloat = launcher.crumb == nil ? 26 : 21
        if field.font != font { field.font = font }
        let box = CGRect(x: x + fx, y: IslandState.gap(of: .list) + (IslandState.header - h) / 2, width: IslandState.width - fx - 20, height: h)
        if field.frame != box { field.frame = box }
        let t0 = DispatchTime.now()
        state.rows = launcher.results(field.stringValue)
        lastResultsMs = Double(DispatchTime.now().uptimeNanoseconds - t0.uptimeNanoseconds) / 1e6
        let home = launcher.list == .root && !typed
        // on the home page nothing is chosen until an arrow key says so
        let first = home ? -1 : 0
        let sel = reset ? first : max(first, min(state.selected, state.rows.count - 1))
        put(\.selected, sel)
        if reset { state.stepped += 1 }
        updateKeys()
        refresh()
    }

    /// The bottom line: every key that does something for the chosen row.
    private func updateKeys() {
        guard let launcher else { return }
        var keys: [IslandState.Key] = []
        if state.selected >= 0, state.selected < state.rows.count {
            let c = state.rows[state.selected]
            if !c.enter.isEmpty { keys.append(.init(key: "↵", does: c.enter)) }
            if c.alt != nil { keys.append(.init(key: "⌘↵", does: c.altLabel)) } else if !c.files.isEmpty { keys.append(.init(key: "⌘↵", does: "Buka dengan")) }
            if !c.files.isEmpty {
                keys.append(.init(key: "⌘C", does: "Salin path"))
                if !c.fromShelf { keys.append(.init(key: "⌘L", does: "Ke Laci")) }
                keys.append(.init(key: "⌘R", does: "Finder"))
            }
        }
        if keys.count < 3, state.rows.count > 1 { keys.append(.init(key: "↑↓", does: "Pilih")) }
        if keys.count < 4 { keys += [.init(key: "esc", does: launcher.list == .root ? "Tutup" : "Kembali")] }
        put(\.keys, keys)
        noticeWork?.cancel()
        put(\.notice, state.selected >= 0 && state.selected < state.rows.count && !state.rows[state.selected].files.isEmpty ? "atau seret" : "")
    }

    func controlTextDidChange(_ obj: Notification) { updateResults(reset: true) }

    /// Something else changed what a list shows (Laci, a timer).
    func rowsChanged() { countShelf(); if searching { updateResults() } else { refresh() } }

    /// The mouse chose a row.
    func point(at i: Int) { if state.selected != i, i < state.rows.count { state.selected = i; updateKeys() } }

    // ------------------------------------------------------------------ keys
    private func pressed(_ e: NSEvent) -> Bool {
        guard isOpen, e.window === panel else { return false }
        let editor = panel.firstResponder as? NSTextView
        let flags = e.modifierFlags
        if flags.contains(.option) || flags.contains(.control) { return false }
        var ctx = IslandKeys.Context()
        ctx.tiles = state.page == .home
        ctx.columns = Launcher.columns
        ctx.notes = editingNotes
        ctx.tool = tool != nil
        ctx.typed = state.typed
        ctx.composing = editor?.hasMarkedText() ?? false
        ctx.textSelected = (editor?.selectedRange().length ?? 0) > 0
        if searching, state.selected >= 0, state.selected < state.rows.count { ctx.file = !state.rows[state.selected].files.isEmpty; ctx.alt = state.rows[state.selected].alt != nil }
        guard let a = IslandKeys.action(key: e.keyCode, chars: e.charactersIgnoringModifiers ?? "", command: flags.contains(.command), shift: flags.contains(.shift), ctx) else { return false }
        perform(a)
        return true
    }

    func perform(_ a: IslandKeys.Action) {
        let editor = panel.firstResponder as? NSTextView
        switch a {
        case .back: back()
        case .move(let d):
            let to = state.selected < 0 ? 0 : IslandKeys.moved(state.selected, by: d, count: state.rows.count)
            if to != state.selected, to < state.rows.count { state.selected = to; state.stepped += 1; updateKeys() }
        case .run: run(state.selected)
        case .openWith: openWith()
        case .copyPath: withFiles { files, _ in closeSearch(); FileActions.copyPath(files); showToast(icon: "copy", text: files.count == 1 ? "Path disalin" : "\(files.count) path disalin", seconds: 2) }
        case .reveal: withFiles { files, c in launcher?.used(c); closeSearch(); FileActions.reveal(files) }
        case .toShelf: withFiles { files, _ in
            let n = shelf?.add(files) ?? 0
            updateKeys()
            say(n == 0 ? "Sudah ada di Laci" : "Masuk Laci ✓")
        }
        case .newNote where editingNotes: newNote()
        case .newNote where notes?.full == true: say(IslandController.fullBoard)
        case .newNote: let t = field.stringValue.trimmingCharacters(in: .whitespaces); closeSearch(); launcher?.addNote(t)
        case .edit(let e):
            switch e {
            case .copy: editor?.copy(nil)
            case .paste: editor?.pasteAsPlainText(nil)
            case .cut: editor?.cut(nil)
            case .selectAll: editor?.selectAll(nil)
            case .undo: editor?.undoManager?.undo()
            case .redo: editor?.undoManager?.redo()
            }
        }
    }

    private func withFiles(_ then: ([URL], Command) -> Void) {
        guard searching, state.selected >= 0, state.selected < state.rows.count, !state.rows[state.selected].files.isEmpty else { return }
        then(state.rows[state.selected].files, state.rows[state.selected])
    }

    static let fullBoard = "Papan penuh, paling banyak \(Stickies.limit) sticky"

    /// A short answer in the bottom line.
    private func say(_ text: String) {
        put(\.notice, text)
        noticeWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.updateKeys() }
        noticeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)
    }

    func run(_ i: Int) {
        guard searching, i >= 0, i < state.rows.count else { return }
        let c = state.rows[i]
        launcher?.used(c)
        if c.keepOpen {
            c.run()
            guard searching else { return }
            field.stringValue = ""
            updateResults(reset: true)
            focusField()
            return
        }
        closeSearch()
        c.run()
    }

    // ------------------------------------------------------------------ open with
    private func openWith() {
        let i = state.selected
        guard i >= 0, i < state.rows.count else { return }
        let c = state.rows[i]
        if let alt = c.alt { closeSearch(); alt(); return }
        guard !c.files.isEmpty, let row = rowViews.object(forKey: i as NSNumber), row.window != nil else { return }
        openWithMenu(c).popUp(positioning: nil, at: NSPoint(x: row.bounds.maxX - 236, y: row.bounds.maxY - 2), in: row)
    }

    private func openWithMenu(_ c: Command) -> NSMenu {
        let m = NSMenu(title: "Buka dengan")
        m.appearance = NSAppearance(named: .darkAqua)
        m.addItem(.sectionHeader(title: "Buka dengan"))
        guard let first = c.files.first else { return m }
        let with = { [weak self] (app: URL) in self?.launcher?.used(c); self?.closeSearch(); FileActions.open(c.files, with: app) }
        if c.folder {
            m.addItem(MenuItem("Claude Code", icon: NSImage(systemSymbolName: "apple.terminal.fill", accessibilityDescription: nil)) { [weak self] in self?.closeSearch(); Projects.claude(in: first) })
        }
        for app in FileActions.apps(for: first).prefix(9) { m.addItem(MenuItem(FileActions.name(app), icon: FileActions.icon(app, folder: false)) { with(app) }) }
        m.addItem(.separator())
        m.addItem(MenuItem("Lainnya…") { [weak self] in self?.closeSearch(); FileActions.chooseApp { FileActions.open(c.files, with: $0) } })
        return m
    }

    /// The right click: the same things as the bottom line, by name.
    func showMenu(_ i: Int, at p: NSPoint, in view: NSView) {
        guard i < state.rows.count else { return }
        let c = state.rows[i]
        let m = NSMenu()
        m.appearance = NSAppearance(named: .darkAqua)
        func add(_ title: String, _ key: String, _ act: @escaping () -> Void) { m.addItem(MenuItem(title, key: key, act)) }
        if !c.enter.isEmpty { add(c.enter, "\r") { [weak self] in self?.run(i) }; m.items.last?.keyEquivalentModifierMask = [] }
        if let alt = c.alt { add(c.altLabel, "\r") { [weak self] in self?.closeSearch(); alt() } }
        if !c.files.isEmpty {
            let w = NSMenuItem(title: "Buka dengan", action: nil, keyEquivalent: "")
            let sub = openWithMenu(c)
            sub.removeItem(at: 0)
            w.submenu = sub
            m.addItem(w)
            m.addItem(.separator())
            add("Salin path", "c") { [weak self] in self?.perform(.copyPath) }
            if !c.fromShelf { add("Taruh di Laci", "l") { [weak self] in self?.perform(.toShelf) } }
            add("Tampilkan di Finder", "r") { [weak self] in self?.perform(.reveal) }
        }
        if m.items.isEmpty { return }
        m.popUp(positioning: nil, at: p, in: view)
    }

    // ------------------------------------------------------------------ files going out
    /// The row's files follow the pointer; the island gets out of the way until they land.
    func drag(_ i: Int, event: NSEvent) {
        guard searching, i < state.rows.count, !state.rows[i].files.isEmpty else { return }
        let c = state.rows[i], p = host.convert(event.locationInWindow, from: nil)
        let items = c.files.enumerated().map { k, url -> NSDraggingItem in
            let item = NSDraggingItem(pasteboardWriter: url as NSURL)
            let img = IslandDrag.image(url, icon: FileActions.icon(url, folder: c.folder))
            let d = CGFloat(min(k, 4)) * 6
            item.setDraggingFrame(CGRect(x: p.x - 20 + d, y: p.y - 22 + d, width: img.size.width, height: img.size.height), contents: img)
            return item
        }
        dragSource.ended = { [weak self] op in self?.dragEnded(c, op) }
        dragging = true
        host.beginDraggingSession(with: items, event: event, source: dragSource)
        field.isHidden = true
        refresh()
    }

    private func dragEnded(_ c: Command, _ op: NSDragOperation) {
        dragging = false
        guard op == [] else {
            // it landed: out of the drawer, and the keyboard goes back to where it was
            launcher?.used(c)
            if c.fromShelf { shelf?.remove(c.files) }
            closeSearch()
            return
        }
        // let go over nothing: the list is still there to try again
        if panel.isKeyWindow { field.isHidden = false; focusField(); refresh() } else { closeSearch() }
    }

    // ------------------------------------------------------------------ files coming in
    func drop(over n: Int) -> Bool {
        dropping = shelf == nil ? 0 : n
        refresh()
        return dropping > 0
    }
    func dropped(_ urls: [URL]) -> Bool {
        dropping = 0
        guard let shelf, !urls.isEmpty else { refresh(); return false }
        let n = shelf.add(urls)
        showToast(icon: "tray", text: n == 0 ? "Sudah ada di Laci" : "\(n) file masuk Laci", seconds: 2.5)
        return true
    }

    // ------------------------------------------------------------------ other apps
    /// The page of another app: chess, the transcript.
    func openTool(_ page: IslandState.Page) {
        guard tool != page else { return }
        leaveSearch(); leaveNotes()
        tool = page
        if page == .chess { chess?.app.wake() }
        refresh()
        takeKeys(nil)
    }
    func closeTool() {
        guard tool != nil else { return }
        tool = nil
        giveKeysBack()
        refresh()
    }

    // ------------------------------------------------------------------ notes
    /// The notes page, on this sticky or on the one that was open last.
    func openNotes(_ id: String? = nil) {
        guard let notes else { return }
        if !editingNotes {
            leaveSearch(); tool = nil
            editingNotes = true
            put(\.noteGone, false)
        } else { shut() }
        // an empty board starts with a sticky to write on
        let n = id.flatMap { notes[$0] } ?? state.noteOpen.flatMap { notes[$0] } ?? notes.all.first ?? notes.add()
        listNotes()
        show(n)
        refresh()
        takeKeys(noteView)
    }

    func closeNotes() {
        guard editingNotes else { return }
        leaveNotes()
        giveKeysBack()
        refresh()
    }

    private func show(_ n: Stickies.Sticky) {
        note = (n.id, n.text)
        noteView.show(n.text)
        put(\.noteOpen, n.id); put(\.notePaper, n.colour); put(\.noteTags, noteView.pens)
        noteView.scrollRangeToVisible(noteView.selectedRange())
    }
    /// The open sticky back on the board; an empty one goes.
    private func shut() {
        guard let n = note else { return }
        note = nil
        notes?.close(n.id, was: n.was)
    }

    func selectNote(_ id: String) {
        guard note?.id != id else { return }
        shut()
        guard let n = notes?[id] else { return }
        show(n)
        panel.makeFirstResponder(noteView)
    }
    func newNote() {
        guard let notes, !notes.full else { return }
        shut()
        show(notes.add())
        panel.makeFirstResponder(noteView)
    }
    func paperNote(_ colour: String) {
        guard let n = note else { return }
        notes?.set(n.id, colour: colour)
        put(\.notePaper, colour)
        panel.makeFirstResponder(noteView)
    }
    func discardNote() {
        guard let n = note, let notes, let s = notes[n.id] else { return }
        let i = notes.all.firstIndex(of: s) ?? 0
        note = nil
        notes.remove(n.id)
        if !s.blank { sayGone() }
        // the one that took its place
        show(notes.all.isEmpty ? notes.add() : notes.all[min(i, notes.all.count - 1)])
        panel.makeFirstResponder(noteView)
    }
    func putBackNote() {
        goneWork?.cancel()
        put(\.noteGone, false)
        guard let s = notes?.putBack() else { return }
        shut()
        show(s)
        panel.makeFirstResponder(noteView)
    }
    private func sayGone() {
        put(\.noteGone, true)
        goneWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.put(\.noteGone, false) }
        goneWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: work)
    }

    /// The names in the list: the stickies changed.
    func listNotes() {
        guard editingNotes, let notes else { return }
        put(\.noteList, notes.all.map { .init(id: $0.id, name: $0.name, colour: $0.colour) })
    }

    /// A pen: on the selected words, or the caret's whole line.
    func styleNotes(_ tag: String) {
        noteView.pen(tag)
        panel.makeFirstResponder(noteView)
    }

    func fill(_ text: String) { field.stringValue = text; updateResults(reset: true); field.currentEditor()?.moveToEndOfDocument(nil) }

    // ------------------------------------------------------------------ for `Guardia --snapshot`
    struct Preview { var search: String?; var list: Launcher.List = .root; var note: String?; var hover = false; var dropping = 0; var dragging = false; var selected: Int?; var tool: IslandState.Page? }
    /// The island in some state, as an image, without taking the keyboard or touching the screen.
    func picture(_ p: Preview) -> NSBitmapImageRep? {
        searching = p.search != nil; editingNotes = p.note != nil; tool = p.tool
        hover = p.hover; dropping = p.dropping; dragging = p.dragging
        field.isHidden = p.search == nil; noteScroll.isHidden = p.note == nil
        if let q = p.search { launcher?.enter(p.list); field.stringValue = q; updateResults(reset: true); if let s = p.selected { state.selected = s; updateKeys() } }
        if let id = p.note, let n = notes?[id] { listNotes(); show(n) }
        countShelf()
        refresh(animated: false)
        host.setFrameSize(panel.frame.size)
        for _ in 0..<2 { host.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
        host.cacheDisplay(in: host.bounds, to: rep)
        return rep
    }
}
