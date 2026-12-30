import AppKit

// What fills the screen, and what is under the pointer. Read from the window server; nothing is changed.
enum Spaces {
    /// What fills the screen: the apps of the full-screen Space showing on it (`space`: macOS
    /// hides the Dock there), or on an ordinary desktop the app in front when one of its windows
    /// covers the whole screen. Nil when neither. Window sizes alone can't tell full screen:
    /// Chrome splits itself there into toolbar windows and a page window below them.
    static func fullScreen(on screen: NSScreen) -> (apps: [String], space: Bool)? {
        if let apps = spaceApps(on: screen) { return (apps, true) }
        return coveringApp(on: screen).map { ([$0], false) }
    }

    /// Whether an ordinary window of this process is on the screen.
    static func showsWindow(_ pid: pid_t) -> Bool {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.contains { ($0[kCGWindowOwnerPID as String] as? Int32) == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }
    }

    // SkyLight, the window server's private framework, loaded at run time and only read: its
    // list of Spaces says which one each display shows and whose it is.
    private typealias MainConnection = @convention(c) () -> Int32
    private typealias CopySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?
    private static let copySpaces: (() -> [[String: Any]]?)? = {
        guard let h = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW),
              let c = dlsym(h, "SLSMainConnectionID") ?? dlsym(h, "CGSMainConnectionID"),
              let s = dlsym(h, "SLSCopyManagedDisplaySpaces") ?? dlsym(h, "CGSCopyManagedDisplaySpaces") else { return nil }
        let connection = unsafeBitCast(c, to: MainConnection.self), copy = unsafeBitCast(s, to: CopySpaces.self)
        return { copy(connection())?.takeRetainedValue() as? [[String: Any]] }
    }()

    /// The bundle ids of the apps in the full-screen Space `screen` shows now (two in Split
    /// View), or nil when it shows an ordinary desktop or the Spaces can't be read.
    private static func spaceApps(on screen: NSScreen) -> [String]? {
        guard let displays = copySpaces?() else { return nil }
        let uuid = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)
            .flatMap { CGDisplayCreateUUIDFromDisplayID($0.uint32Value)?.takeRetainedValue() }
            .map { CFUUIDCreateString(nil, $0) as String } ?? ""
        // one entry per display ("Main" for all of them when displays share their Spaces)
        let display = displays.first { ($0["Display Identifier"] as? String)?.caseInsensitiveCompare(uuid) == .orderedSame } ?? displays.first
        // type 4 is a full-screen Space; its tiles are the apps in it
        guard let space = display?["Current Space"] as? [String: Any], (space["type"] as? Int) == 4 else { return nil }
        let tiles = ((space["TileLayoutManager"] as? [String: Any])?["TileSpaces"] as? [[String: Any]]) ?? []
        let pids = ([space["pid"]] + tiles.map { $0["pid"] }).compactMap { ($0 as? NSNumber)?.int32Value }
        return Set(pids).compactMap { NSRunningApplication(processIdentifier: $0)?.bundleIdentifier }
    }

    /// The bundle id of the app in front when one of its windows covers the whole screen (a
    /// window as big as the screen, no full-screen Space), else nil.
    private static func coveringApp(on screen: NSScreen) -> String? {
        guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let main = NSScreen.screens.first,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return nil }
        // window bounds are in top-left coordinates, measured from the main screen's top
        let target = CGRect(x: screen.frame.minX, y: main.frame.maxY - screen.frame.maxY, width: screen.frame.width, height: screen.frame.height)
        for w in list {
            guard (w[kCGWindowOwnerPID as String] as? Int32) == app.processIdentifier, (w[kCGWindowLayer as String] as? Int) == 0,
                  let b = w[kCGWindowBounds as String] as? [String: CGFloat] else { continue }
            let r = CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0)
            if r.minX <= target.minX + 2 && r.minY <= target.minY + 2 && r.maxX >= target.maxX - 2 && r.maxY >= target.maxY - 2 {
                return app.bundleIdentifier ?? "?"
            }
        }
        return nil
    }

    // ------------------------------------------------------------------ only on a desktop
    // A window first put up on a full-screen Space stays bound to it and never shows on the desktop
    // again. So what belongs on every desktop waits for the first ordinary one.
    private static var waiting: [() -> Void] = [], watching = false
    static func onDesktop(_ run: @escaping () -> Void) {
        guard let screen = NSScreen.screens.first, spaceApps(on: screen) != nil else { run(); return }
        waiting.append(run)
        guard !watching else { return }
        watching = true
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { _ in
            // the list of Spaces settles a moment after the switch
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                guard !waiting.isEmpty, let s = NSScreen.screens.first, spaceApps(on: s) == nil else { return }
                let all = waiting
                waiting = []
                all.forEach { $0() }
            }
        }
    }

    // ------------------------------------------------------------------ under the pointer
    private static var layers: [Int: Bool] = [:]
    /// Whether the desktop is what one sees at `p`: no window of another app over it (the Dock doesn't count).
    static func desktop(at p: CGPoint) -> Bool {
        let n = NSWindow.windowNumber(at: p, belowWindowWithWindowNumber: 0)
        guard n > 0 else { return true }
        if let known = layers[n] { return known }
        let info = (CGWindowListCopyWindowInfo([.optionIncludingWindow], CGWindowID(n)) as? [[String: Any]])?.first
        let layer = info?[kCGWindowLayer as String] as? Int ?? 0
        let open = layer < 0 || layer == Int(CGWindowLevelForKey(.dockWindow)) || (info?[kCGWindowOwnerPID as String] as? Int32) == ProcessInfo.processInfo.processIdentifier
        if layers.count > 200 { layers = [:] }
        layers[n] = open
        return open
    }
}
