import AppKit
import Carbon.HIToolbox

final class AppDelegate: NSObject, NSApplicationDelegate {
    let wallpaper = WallpaperController()
    let island = IslandController()
    let pet = PetController()
    let maestra = PetController(cat: .maestra)
    // the two cats together: their moods, the things that happen to both, their games
    lazy var household = Household(maestro: pet, maestra: maestra)
    let music = NowPlaying()
    let power = Power()
    let focus = FocusTimer()
    let alarms = Alarms()
    let focusGuard = FocusGuard()
    let ringer = Ringer()
    let folderIcons = FolderIcons()
    let iconWatch = IconWatch()
    // what the room shows: notes, GitHub, the internet, batteries, the Mac's load, weather
    let widgets = Widgets()
    let notes = Notes()
    let photos = Photos()
    lazy var shelf = Shelf()
    let sessions = ClaudeSessions()
    let net = NetPing()
    let github = GitHubStreak()
    let load = SystemLoad()
    let batteries = Batteries()
    let weather = Weather()
    // every app and file by name, for the island
    let index = SearchIndex()
    let apps = AppList()
    lazy var files = IndexWatcher(index: index, apps: apps)
    lazy var launcher = Launcher(music: music, timer: focus, alarms: alarms, focus: focusGuard, pet: pet)
    private var searchKey: Hotkey?
    private var searchKeyName = ""
    private var iconCheck: Timer?
    private let prefs = UserDefaults.standard

    private var wallpaperOn: Bool { get { prefs.object(forKey: "wallpaper") as? Bool ?? true } set { prefs.set(newValue, forKey: "wallpaper") } }
    private var petOn: Bool { get { prefs.object(forKey: "pet") as? Bool ?? true } set { prefs.set(newValue, forKey: "pet") } }
    private var maestraOn: Bool { get { prefs.object(forKey: "maestra") as? Bool ?? true } set { prefs.set(newValue, forKey: "maestra") } }
    private var islandOn: Bool { get { prefs.object(forKey: "island") as? Bool ?? true } set { prefs.set(newValue, forKey: "island") } }

    func applicationDidFinishLaunching(_ note: Notification) {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--set-wallpaper"), i + 1 < args.count {
            DesktopPicture.set(URL(fileURLWithPath: args[i + 1]))
            exit(0)
        }
        if args.contains("--restore-wallpaper") { DesktopPicture.restore(); exit(0) }
        if let i = args.firstIndex(of: "--set-icons"), i + 1 < args.count { exit(AppIcons.apply(args[i + 1]) ? 0 : 1) }
        if let i = args.firstIndex(of: "--restore-icons"), i + 1 < args.count { exit(AppIcons.restore(args[i + 1]) ? 0 : 1) }
        if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
            island.timer = focus
            island.launcher = launcher
            // notes of its own too: closing the notes page saves it, and here the page is made up
            let page = Notes(file: FileManager.default.temporaryDirectory.appendingPathComponent("guardia-snapshot/notes.txt"))
            island.notes = page
            launcher.notes = page
            launcher.photos = photos
            launcher.switches = { [weak self] in self?.switches() ?? [] }
            // a drawer of its own, so the snapshot never touches the real Laci
            let sample = Shelf(file: FileManager.default.temporaryDirectory.appendingPathComponent("guardia-snapshot-laci.json"))
            sample.clear()
            let repo = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
            sample.add(["README.md", "DESIGN.md", "docs/HANDOFF.md"].map { AppIcons.repo?.appendingPathComponent($0) ?? repo.appendingPathComponent($0) })
            island.shelf = sample
            launcher.shelf = sample
            Snapshot.run(into: CommandLine.arguments[i + 1], delegate: self)
            return
        }
        power.start()
        wallpaper.lowPower = !power.state.onAC
        // the room is always there: live, or a still of itself when "Wallpaper hidup" is off
        wallpaper.start(live: wallpaperOn)

        island.timer = focus
        island.launcher = launcher
        island.power = power.state
        island.notes = notes
        launcher.notes = notes
        launcher.openNotes = { [weak self] in self?.island.openNotes() }
        launcher.photos = photos
        launcher.switches = { [weak self] in self?.switches() ?? [] }
        island.shelf = shelf
        launcher.shelf = shelf
        shelf.onChange = { [weak self] in self?.island.rowsChanged() }
        launcher.index = index
        launcher.apps = apps
        launcher.refused = { [weak self] in self?.files.refused ?? [] }
        launcher.waiting = { [weak self] in self?.files.waiting ?? [] }
        launcher.onNoted = { [weak self] in self?.island.showToast(icon: "note", text: "Dicatat di papan", seconds: 2) }
        files.start()
        startWidgets()
        launcher.fill = { [weak self] t in self?.island.fill(t) }
        island.actions = (
            prev: { [weak self] in self?.music.previous() },
            play: { [weak self] in self?.music.playPause() },
            next: { [weak self] in self?.music.next() }
        )
        focusGuard.timer = focus
        focusGuard.pet = pet
        focusGuard.island = island
        focusGuard.onChange = { [weak self] in guard let self else { return }; self.island.focusOn = self.focusGuard.on }
        alarms.onRing = { [weak self] a in
            guard let self else { return }
            self.ring(title: "Alarm \(Alarms.clock(a.date))", subtitle: a.label.isEmpty ? "sudah waktunya" : a.label,
                      action: ("tunda 5 menit", { [weak self] in self?.alarms.snooze(a) }))
        }
        alarms.onMissed = { [weak self] a in self?.island.showToast(icon: "bell", text: "Alarm \(Alarms.clock(a.date)) terlewat saat Mac tidur", seconds: 8) }
        alarms.onChange = { [weak self] in self?.island.refresh() }
        alarms.start()
        // no menu of its own: a right click opens the island too
        island.onMenu = { [weak self] in self?.openSearch() }
        if islandOn { island.start() }
        if petOn { pet.start() }
        if maestraOn { maestra.start() }
        household.mood.lowBattery = !power.state.onAC && power.state.percent <= 20
        household.start()
        wallpaper.onThunder = { [weak self] in self?.household.thunder() }
        takeSearchKey()

        var lastArt = 0
        music.onChange = { [weak self] t, isNew in
            guard let self else { return }
            self.island.nowPlaying = t
            self.household.mood.music = t?.playing ?? false
            if isNew { self.island.trackChanged() }
            let artKey = (t?.id.hashValue ?? 0) ^ (t?.artHex.count ?? 0)
            if isNew || artKey != lastArt { lastArt = artKey; self.wallpaper.setNowPlaying(t) }
        }
        music.start()

        power.onChange = { [weak self] old, new in
            guard let self else { return }
            self.island.power = new
            self.wallpaper.lowPower = !new.onAC
            self.batteries.publish()
            self.household.mood.lowBattery = !new.onAC && new.percent <= 20
            if new.onAC && !old.onAC { self.island.showToast(icon: "plug", text: "Ngecas · \(new.percent)%"); self.household.plugged() }
            if !new.onAC && new.percent <= 15 && old.percent > 15 { self.island.showToast(icon: "low", text: "Baterai tinggal \(new.percent)%", seconds: 5) }
        }
        focus.onChange = { [weak self] in self?.island.rowsChanged() }
        focus.onFinish = { [weak self] kind, name in
            guard let self else { return }
            switch kind {
            case .focus:
                self.focusGuard.end()
                self.ring(title: "Fokus selesai", subtitle: "Maestro bangga.", action: nil)
            case .timer:
                self.ring(title: "Timer selesai", subtitle: name, action: ("tambah 5 menit", { [weak self] in self?.focus.start(seconds: 300, kind: .timer, label: name == "timer" ? "" : name) }))
            }
        }

        // an app that updates itself loses its paper icon (and shows a folder): yours get it back
        // on their own; the system's need the password, so the island says so now and then
        iconWatch.onHeal = { [weak self] fixed, refused in
            guard let self else { return }
            if let e = fixed.first {
                let open = fixed.contains { e in NSWorkspace.shared.runningApplications.contains { $0.bundleURL?.path == e.app } }
                let names = fixed.count == 1 ? e.name : "\(fixed.count) app"
                self.island.showToast(icon: "cat", text: "Ikon \(names) dipasang lagi setelah update" + (open ? " · buka ulang app-nya" : ""), seconds: 8)
            } else if let e = refused.first {
                self.island.showToast(icon: "cat", text: "macOS menolak memasang ikon \(e.name) · izinkan Guardia di App Management", seconds: 10)
            }
        }
        iconWatch.start()
        let checkIcons = { [weak self] in
            let lost = AppIcons.missing().filter { (try? FileManager.default.attributesOfItem(atPath: $0.app))?[.ownerAccountID] as? NSNumber != NSNumber(value: getuid()) }
            guard let self, !lost.isEmpty else { return }
            self.island.showToast(icon: "cat", text: "\(lost.count) ikon app hilang setelah update · buka island, ketik “ikon”", seconds: 8)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: checkIcons)
        folderIcons.start()
        iconCheck = Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { _ in checkIcons() }

    }

    /// Every source of the room's widgets reports to `widgets`, which hands the changes to the page.
    private func startWidgets() {
        widgets.wallpaper = wallpaper
        notes.onChange = { [weak self] t in self?.widgets.set("notes", t) }
        widgets.set("notes", notes.text)
        let frames = { (urls: [String?]) -> [Any] in urls.map { $0 as Any? ?? NSNull() } }
        photos.onChange = { [weak self] urls in self?.widgets.set("photos", frames(urls)) }
        widgets.set("photos", frames(photos.urls))
        net.onChange = { [weak self] p in self?.widgets.set("net", p) }
        net.start()
        // the cats watch Claude work, and hear when a session hands the turn back
        sessions.onWork = { [weak self] busy, done in
            guard let self else { return }
            self.household.mood.claude = busy
            if let done { self.household.handBack(done) }
        }
        sessions.start()
        github.onChange = { [weak self] card in self?.widgets.set("github", card) }
        github.start()
        load.onChange = { [weak self] level in
            self?.widgets.set("load", level)
            self?.household.mood.hot = level == "red"
        }
        load.start()
        batteries.onChange = { [weak self] dials in self?.widgets.set("batteries", dials) }
        batteries.start()
        weather.onLocation = { [weak self] lat, lon in self?.wallpaper.setLocation(lat, lon) }
        weather.onWeather = { [weak self] w in self?.showWeather(w) }
        weather.start()
    }

    /// The window shows it; the cats curl up when it rains.
    private func showWeather(_ w: [String: Any]) {
        widgets.set("weather", w)
        let kind = w["kind"] as? String
        household.mood.rain = kind == "rain" || kind == "storm"
    }

    /// The island rings with a bell until dismissed (a minute at most); the cats come running to
    /// the middle and meow until it is (a click on either dismisses it).
    private var ringID = 0
    private func ring(title: String, subtitle: String, action: (String, () -> Void)?) {
        ringID += 1
        let id = ringID
        let stop = { [weak self] in
            guard let self, self.ringID == id else { return }
            self.ringer.stop(); self.island.endRing(); self.household.alertEnd()
        }
        ringer.start()
        household.alert(dismiss: stop)
        island.ring(title: title, subtitle: subtitle, action: action.map { a in (a.0, { stop(); a.1() }) }, dismiss: stop)
        DispatchQueue.main.asyncAfter(deadline: .now() + 62) { stop() }
    }

    // guardia://focus/25 · guardia://stop · guardia://pet/off · guardia://maestra/on ·
    // guardia://pet/try/thunder (claude, meal, chase, groom, swat, plug) · guardia://weather/rain
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            let parts = ([url.host ?? ""] + url.pathComponents.filter { $0 != "/" })
            switch parts.first {
            case "focus": focusGuard.begin(minutes: Int(parts.dropFirst().first ?? "25") ?? 25)
            case "stop": launcher.stopTimer()
            case "search": openSearch(parts.dropFirst().joined(separator: "/"))
            // after scripts/spotlight-key.sh changed who has ⌘Space
            case "keys": takeSearchKey()
            case "pet":
                switch parts.dropFirst().first {
                case "on": setPet(true)
                case "off": setPet(false)
                case "try": household.show(parts.dropFirst(2).first ?? "")
                default: break
                }
            case "maestra":
                switch parts.dropFirst().first {
                case "on": setMaestra(true)
                case "off": setMaestra(false)
                default: break
                }
            case "wallpaper":
                switch parts.dropFirst().first {
                case "on": setWallpaper(true)
                case "off": setWallpaper(false)
                // takes the GPU context away, the way macOS can: the page should bring itself back
                case "lose": wallpaper.broadcast("document.getElementById('view').getContext('webgl2').getExtension('WEBGL_lose_context').loseContext()")
                default: wallpaper.verify()
                }
            case "island":
                switch parts.dropFirst().first {
                case "off": setIsland(false)
                case "close": island.closeSearch(); island.closeNotes()
                case "notes": island.openNotes()
                default: setIsland(true)
                }
            case "playpause": music.playPause()
            case "icons":
                // guardia://icons/apply · guardia://icons/restore: run the icon script in a terminal of
                // the user's own (only a terminal they allow may change other apps)
                let verb = parts.dropFirst().first == "restore" ? "restore" : "apply"
                if let repo = AppIcons.repo { Projects.terminal(in: repo, run: "./scripts/app-icons.sh \(verb)") }
            case "status": writeStatus()
            case "weather":
                // guardia://weather/rain (clear, partly, cloudy, rain, storm, fog): try a sky until
                // the next real report, at most twenty minutes later
                if let kind = parts.dropFirst().first { showWeather(["kind": kind, "amount": 0.7]) }
            default: break
            }
        }
    }

    private func openSearch(_ text: String = "") {
        if !islandOn { setIsland(true) }
        island.openSearch(text)
    }

    /// ⌘Space opens (and closes) the island from anywhere, full-screen apps too. While Spotlight has
    /// it, ⌃Space does, and the island says so once.
    private func takeSearchKey() {
        let taken = Hotkey.takenBySystem(keyCode: kVK_Space, modifiers: cmdKey)
        searchKey = nil
        searchKey = Hotkey(keyCode: kVK_Space, modifiers: taken ? controlKey : cmdKey, id: 1) { [weak self] in
            guard let self else { return }
            if self.island.searching { self.island.closeSearch() } else if self.island.editingNotes { self.island.closeNotes() } else { self.openSearch() }
        }
        searchKeyName = taken ? "⌃Space" : "⌘Space"
        if taken || searchKey?.registered != true, !prefs.bool(forKey: "saidKeyTaken") {
            prefs.set(true, forKey: "saidKeyTaken")
            island.showToast(icon: "key", text: searchKey?.registered == true ? "⌘Space masih dipakai Spotlight · tekan ⌃Space" : "Pintasan dipakai app lain · klik island", seconds: 10)
        } else if !taken { prefs.removeObject(forKey: "saidKeyTaken") }
    }

    /// The switches the menu bar used to hold, as rows in the island's search.
    private func switches() -> [Command] {
        let state = { (on: Bool) in on ? "Menyala" : "Mati" }, verb = { (on: Bool) in on ? "Matikan" : "Nyalakan" }
        return [
            Command(title: "Maestro", subtitle: state(petOn), icon: .cat, keywords: "maestro kucing cat nyala mati sembunyikan", enter: verb(petOn)) { [weak self] in self.map { $0.setPet(!$0.petOn) } },
            Command(title: "Maestra", subtitle: state(maestraOn), icon: .cat, keywords: "maestra kucing cat nyala mati sembunyikan", enter: verb(maestraOn)) { [weak self] in self.map { $0.setMaestra(!$0.maestraOn) } },
            Command(title: "Wallpaper hidup", subtitle: wallpaperOn ? "Menyala" : "Beku jadi gambar diam", icon: .home,
                    keywords: "wallpaper kamar hidup beku diam hemat", enter: wallpaperOn ? "Bekukan" : "Hidupkan") { [weak self] in self.map { $0.setWallpaper(!$0.wallpaperOn) } },
            Command(title: "Keluar dari Guardia", subtitle: "Kamar, island, dan kucing berhenti sampai login berikutnya", icon: .stop,
                    keywords: "keluar quit tutup guardia matikan", enter: "Keluar") { [weak self] in self?.quit() },
        ]
    }

    private func setPet(_ on: Bool) { petOn = on; on ? pet.start() : pet.stop() }
    private func setMaestra(_ on: Bool) { maestraOn = on; on ? maestra.start() : maestra.stop() }
    private func setIsland(_ on: Bool) { islandOn = on; on ? island.start() : island.stop() }
    private func setWallpaper(_ on: Bool) {
        wallpaperOn = on
        wallpaper.setLive(on)
        if on { wallpaper.setNowPlaying(music.track) }
    }

    /// guardia://status writes what each part is doing to ~/.guardia/status.json (for checking from a terminal).
    private func writeStatus() {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".guardia")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let mood = household.mood
        let s: [String: Any] = ["time": ISO8601DateFormatter().string(from: Date()), "pet": pet.debugState, "maestra": maestra.debugState,
                                "household": household.debugState.merging(["mood": ["rain": mood.rain, "music": mood.music, "lowBattery": mood.lowBattery,
                                                                                      "hot": mood.hot, "claude": mood.claude]]) { a, _ in a },
                                "wallpaper": wallpaper.debugState,
                                "island": ["running": island.running, "searching": island.searching, "notes": island.editingNotes, "resultsMs": island.lastResultsMs], "folders": folderIcons.debugState, "appIcons": iconWatch.debugState,
                                "focus": focusGuard.on, "timer": focus.running, "alarms": alarms.list.count,
                                "widgets": widgets.debugState, "load": load.debug, "weather": weather.debug, "hotkey": searchKey?.registered ?? false, "hotkeyName": searchKeyName, "search": files.debugState]
        if let d = try? JSONSerialization.data(withJSONObject: s, options: [.prettyPrinted, .sortedKeys]) { try? d.write(to: dir.appendingPathComponent("status.json")) }
    }
    private func quit() { notes.flush(); NSApp.terminate(nil) }
}

// The still of the room as the system desktop picture (lock screen, Mission Control),
// remembering what was there before so uninstall can put it back.
enum DesktopPicture {
    static let key = "previousDesktopPictures"
    static func set(_ url: URL) {
        let ws = NSWorkspace.shared
        var previous = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        for screen in NSScreen.screens {
            let id = String(screen.displayID ?? 0)
            if previous[id] == nil, let cur = ws.desktopImageURL(for: screen), cur != url { previous[id] = cur.path }
            try? ws.setDesktopImageURL(url, for: screen, options: [.imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue, .allowClipping: true])
        }
        UserDefaults.standard.set(previous, forKey: key)
    }
    static func restore() {
        let ws = NSWorkspace.shared
        let previous = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        for screen in NSScreen.screens {
            guard let path = previous[String(screen.displayID ?? 0)] ?? previous.values.first else { continue }
            try? ws.setDesktopImageURL(URL(fileURLWithPath: path), for: screen, options: [:])
        }
        UserDefaults.standard.removeObject(forKey: key)
    }
}
