import AppKit

// The room, on every display and every Space, under Finder's icons: one picture per time of day
// (Resources/room, drawn by scripts/render-room.mjs) and on it what changes, printed the same way.
// The light changes slowly at five, ten, three and six o'clock. Nothing is measured or drawn while
// windows cover it.
final class WallpaperController: NSObject {
    let room: Room
    private(set) var mood: Room.Mood
    /// The light of the room now, for the stickies and the cats.
    private(set) var grade: Grade
    var onMood: ((Room.Mood) -> Void)?
    /// Whether any of it can be seen.
    var onVisible: ((Bool) -> Void)?
    private(set) var visible = false
    /// A time of day to look at, whatever the clock says (guardia://kamar/malam).
    var pinned: String? { didSet { look() } }

    private var windows: [CGDirectDisplayID: RoomWindow] = [:]
    private var timer: Timer?
    private(set) var running = false
    private var github: RoomPicture.GitHub?, load = RoomPicture.Load(), ping = RoomPicture.Ping()

    static var resources: URL { Bundle.main.resourceURL!.appendingPathComponent("room") }

    override init() {
        guard let r = Room.load(WallpaperController.resources.appendingPathComponent("room.json")) else { fatalError("room.json is not in the app") }
        room = r
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        mood = r.mood(hour: c.hour ?? 12, minute: c.minute ?? 0)
        grade = Grade(r, mood: mood)
        super.init()
    }

    func start() {
        guard !running else { return }
        running = true
        NotificationCenter.default.addObserver(self, selector: #selector(rebuild), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(seen), name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(look), name: NSWorkspace.didWakeNotification, object: nil)
        ws.addObserver(self, selector: #selector(look), name: NSWorkspace.screensDidWakeNotification, object: nil)
        rebuild()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.look() }
        timer?.tolerance = 15
    }

    @objc private func rebuild() {
        guard running else { return }
        var here = Set<CGDirectDisplayID>()
        for screen in NSScreen.screens {
            guard let id = screen.displayID else { continue }
            here.insert(id)
            let w = windows[id] ?? RoomWindow(screen: screen)
            windows[id] = w
            w.fit(screen, room)
            w.show(room, mood, fade: false)
            w.update(room, grade, github: github, load: load, ping: ping, fade: false)
            w.orderFront(nil)
        }
        for (id, w) in windows where !here.contains(id) { w.orderOut(nil); w.close(); windows[id] = nil }
        seen()
    }

    @objc private func seen() {
        let v = windows.values.contains { $0.occlusionState.contains(.visible) }
        guard v != visible else { return }
        visible = v
        if v { look() }
        onVisible?(v)
    }

    /// Which time of day it is now.
    @objc private func look() {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let next = room.moods.first { $0.name == pinned } ?? room.mood(hour: c.hour ?? 12, minute: c.minute ?? 0)
        guard next.name != mood.name else { return }
        mood = next
        grade = Grade(room, mood: next)
        for w in windows.values { w.show(room, mood, fade: true); w.update(room, grade, github: github, load: load, ping: ping, fade: true) }
        onMood?(next)
    }

    func set(github d: RoomPicture.GitHub?) { guard d != github else { return }; github = d; windows.values.forEach { $0.update(room, grade, github: d, load: load, ping: ping, only: [.github]) } }
    func set(ping d: RoomPicture.Ping) { guard d != ping else { return }; ping = d; windows.values.forEach { $0.update(room, grade, github: github, load: load, ping: d, only: [.ping]) } }
    func set(load d: RoomPicture.Load) { guard d != load else { return }; load = d; windows.values.forEach { $0.update(room, grade, github: github, load: d, ping: ping, only: [.cpu, .ram]) } }

    /// For `guardia://status`.
    var debugState: [String: Any] {
        ["running": running, "mood": mood.name, "visible": visible, "windows": windows.count, "github": github.map { "\($0.streak) hari" } ?? "none",
         "ping": ping.line.rawValue, "cpu": Int((load.cpu * 100).rounded()), "ram": (load.ram * 10).rounded() / 10, "pressure": (load.pressure * 100).rounded() / 100]
    }
}

/// One display's room.
final class RoomWindow: NSWindow {
    // y goes down, as in room.json. AppKit sets the layer's own geometryFlipped from this and
    // undoes one set by hand.
    private final class Wall: NSView { override var isFlipped: Bool { true } }
    private let picture = CALayer()
    private var parts: [RoomPicture.Part: CALayer] = [:]
    private var fit: RoomFit?
    private var shown = "", shownLoad: [RoomPicture.Part: String] = [:]

    init(screen: NSScreen) {
        super.init(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        ignoresMouseEvents = true
        isOpaque = true
        hasShadow = false
        backgroundColor = NSColor(hex: "#93A9BF")
        let v = Wall(frame: CGRect(origin: .zero, size: screen.frame.size))
        v.wantsLayer = true
        v.layer?.masksToBounds = true
        contentView = v
        v.layer?.addSublayer(picture)
        for p in RoomPicture.Part.allCases { let l = CALayer(); parts[p] = l; v.layer?.addSublayer(l) }
        setAccessibilityElement(false)
    }

    func fit(_ screen: NSScreen, _ room: Room) {
        if frame != screen.frame { setFrame(screen.frame, display: true) }
        let f = RoomFit(screen.frame.size, room.geometry)
        guard f != fit else { return }
        fit = f; shown = ""; shownLoad = [:]
        CATransaction.begin(); CATransaction.setDisableActions(true)
        picture.frame = f.onScreen(CGRect(x: 0, y: 0, width: room.geometry.width, height: room.geometry.height))
        CATransaction.commit()
    }

    private var scale: CGFloat { (fit?.k ?? 1) * backingScaleFactor }

    private func set(_ l: CALayer, _ img: CGImage?, fade: Bool) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        l.contents = img
        if fade { let t = CATransition(); t.type = .fade; t.duration = 5; l.add(t, forKey: "light") }
        CATransaction.commit()
    }

    func show(_ room: Room, _ mood: Room.Mood, fade: Bool) {
        guard shown != mood.name else { return }
        shown = mood.name
        let url = WallpaperController.resources.appendingPathComponent(mood.name + ".jpg")
        // decoded once at the size it is needed; the drawing is exactly this Mac's 2880 × 1800
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { return }
        set(picture, img, fade: fade)
    }

    func update(_ room: Room, _ grade: Grade, github: RoomPicture.GitHub?, load: RoomPicture.Load, ping: RoomPicture.Ping, only: Set<RoomPicture.Part> = Set(RoomPicture.Part.allCases), fade: Bool = false) {
        guard let fit else { return }
        let p = RoomPicture(room: room, grade: grade)
        for part in only {
            guard let l = parts[part] else { continue }
            CATransaction.begin(); CATransaction.setDisableActions(true)
            l.frame = fit.onScreen(p.frame(part))
            CATransaction.commit()
            let cpu = "\(Int((load.cpu * 100).rounded()))%", ram = String(format: "%.1f GB", load.ram).replacingOccurrences(of: ".", with: ",")
            switch part {
            case .github: set(l, p.github(github, scale: scale), fade: fade)
            case .ping: set(l, p.ping(ping, scale: scale), fade: fade)
            case .cpu, .ram:
                // drawn again only when the needle or the number really moved
                let v = part == .cpu ? load.cpu : load.pressure, text = part == .cpu ? cpu : ram, key = "\(grade.mood.name) \(text) \(Int(v * 100))"
                guard shownLoad[part] != key else { continue }
                shownLoad[part] = key
                set(l, p.dial(part, v, text, scale: scale), fade: fade)
            }
        }
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? { deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID }
}
