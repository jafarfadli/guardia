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
    // the notes, and the board they hang on
    lazy var notes = Stickies()
    lazy var board = BoardController(store: notes, room: wallpaper.room, grade: wallpaper.grade)
    lazy var photos = Photos()
    lazy var shelf = Shelf()
    // two other apps, driven from the island
    let chess = Chess("catur"), transcript = Transcript("transkrip")
    // what the wall shows, and what the cats notice
    let sessions = ClaudeSessions()
    let net = NetPing()
    let github = GitHubStreak()
    let load = SystemLoad()
    // every app and file by name, for the island
    let index = SearchIndex()
    let apps = AppList()
    lazy var files = IndexWatcher(index: index, apps: apps)
    lazy var launcher = Launcher(music: music, timer: focus, alarms: alarms, focus: focusGuard, pet: pet)
    private var searchKey: Hotkey?
    private var searchKeyName = ""
    private var iconCheck: Timer?
    private let prefs = UserDefaults.standard

    private var petOn: Bool { get { prefs.object(forKey: "pet") as? Bool ?? true } set { prefs.set(newValue, forKey: "pet") } }
    private var maestraOn: Bool { get { prefs.object(forKey: "maestra") as? Bool ?? true } set { prefs.set(newValue, forKey: "maestra") } }
    private var pointerOn: Bool { get { prefs.object(forKey: "pointer") as? Bool ?? true } set { prefs.set(newValue, forKey: "pointer") } }
    private var islandOn: Bool { get { prefs.object(forKey: "island") as? Bool ?? true } set { prefs.set(newValue, forKey: "island") } }

    func applicationDidFinishLaunching(_ note: Notification) {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--set-wallpaper"), i + 1 < args.count {
            DesktopPicture.set(URL(fileURLWithPath: args[i + 1]))
            exit(0)
        }
        if args.contains("--restore-pointer") { exit(Pointer.takeAway() ? 0 : 1) }
        if args.contains("--restore-wallpaper") { DesktopPicture.restore(); exit(0) }
        if let i = args.firstIndex(of: "--set-icons"), i + 1 < args.count { exit(AppIcons.apply(args[i + 1]) ? 0 : 1) }
        if let i = args.firstIndex(of: "--restore-icons"), i + 1 < args.count { exit(AppIcons.restore(args[i + 1]) ? 0 : 1) }
        if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
            island.timer = focus
            island.launcher = launcher
            // notes of its own too: what is written on them here is made up
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("guardia-snapshot-catatan")
            try? FileManager.default.removeItem(at: dir)
            notes = Stickies(dir: dir, old: nil)
            // and photos of its own: one picture, the cats in the other two
            let prints = FileManager.default.temporaryDirectory.appendingPathComponent("guardia-snapshot-foto")
            try? FileManager.default.removeItem(at: prints)
            photos = Photos(dir: prints)
            photos.set(0, from: WallpaperController.resources.appendingPathComponent("sore.jpg"))
            Snapshot.fill(notes)
            island.notes = notes
            launcher.notes = notes
            island.chess = chess
            launcher.chess = chess
            island.transcript = transcript
            launcher.transcript = transcript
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
        // one Guardia at a time: a second one draws everything twice, and only the first hears guardia://
        for other in NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "") where other != .current { other.terminate() }
        // kept by the 3D room; nothing asks where the Mac is any more
        for old in ["location", "wallpaper"] { prefs.removeObject(forKey: old) }
        power.start()
        wallpaper.start()
        notes.onChange = { [weak self] onlyWords in self?.board.reload(onlyWords: onlyWords); self?.island.listNotes() }
        board.openIsland = { [weak self] id in self?.island.openNotes(id) }
        board.photos = photos
        launcher.photos = photos
        island.chess = chess
        launcher.chess = chess
        launcher.openChess = { [weak self] in self?.island.openTool(.chess) }
        chess.onChange = { [weak self] old in
            guard let self else { return }
            let now = self.chess.now
            // the tile and the rows only show whether it runs
            if now.phase != old.phase { self.island.rowsChanged() } else { self.island.refresh() }
            if now.phase == .failed(.ended), old.phase == .on, self.island.tool != .chess { self.island.showToast(icon: "chess", text: "Catur berhenti sendiri", seconds: 5) }
        }
        chess.isInUse = { [unowned self] in Spaces.showsWindow(chess.app.pid) }
        chess.app.begin()
        island.transcript = transcript
        launcher.transcript = transcript
        launcher.openTranscript = { [weak self] in self?.island.openTool(.transcript) }
        transcript.onChange = { [weak self] old in
            guard let self else { return }
            let now = self.transcript.now
            if now.phase != old.phase || (now.state.since == nil) != (old.state.since == nil) { self.island.rowsChanged() } else { self.island.refresh() }
            if old.state.since != nil, now.phase == .off || now.phase == .failed(.silent) { self.island.showToast(icon: "transcript", text: "App transkrip berhenti saat merekam", seconds: 8) }
        }
        transcript.app.begin()
        board.alarms = { [weak self] in self?.alarmRows() ?? [] }
        board.openAlarms = { [weak self] in self?.openSearch(list: .alarm) }
        board.onFull = { [weak self] in self?.island.showToast(icon: "note", text: IslandController.fullBoard, seconds: 3) }
        Spaces.onDesktop { [weak self] in self?.board.start() }

        island.timer = focus
        island.launcher = launcher
        island.power = power.state
        island.notes = notes
        launcher.notes = notes
        launcher.openNotes = { [weak self] id in self?.island.openNotes(id) }
        launcher.switches = { [weak self] in self?.switches() ?? [] }
        island.shelf = shelf
        launcher.shelf = shelf
        shelf.onChange = { [weak self] in self?.island.rowsChanged() }
        launcher.index = index
        launcher.apps = apps
        launcher.refused = { [weak self] in self?.files.refused ?? [] }
        launcher.waiting = { [weak self] in self?.files.waiting ?? [] }
        launcher.onNoted = { [weak self] in self?.island.showToast(icon: "note", text: "Ditempel di papan", seconds: 2) }
        files.start()
        startWall()
        launcher.fill = { [weak self] t in self?.island.fill(t) }
        island.actions = (
            prev: { [weak self] in self?.music.previous() },
            play: { [weak self] in self?.music.playPause() },
            next: { [weak self] in self?.music.next() }
        )
        focusGuard.timer = focus
        focusGuard.pet = pet
        focusGuard.island = island
        focusGuard.onChange = { [weak self] in guard let self else { return }; self.island.focusOn = self.focusGuard.on; self.pet.guarding = self.focusGuard.on }
        alarms.onRing = { [weak self] a in
            guard let self else { return }
            self.ring(title: "Alarm \(Alarms.clock(a.date))", subtitle: a.label.isEmpty ? "sudah waktunya" : a.label,
                      action: ("tunda 5 menit", { [weak self] in self?.alarms.snooze(a) }))
        }
        alarms.onMissed = { [weak self] a in self?.island.showToast(icon: "bell", text: "Alarm \(Alarms.clock(a.date)) terlewat saat Mac tidur", seconds: 8) }
        alarms.onChange = { [weak self] in self?.island.refresh(); self?.board.hangings() }
        alarms.start()
        // no menu of its own: a right click opens the island too
        island.onMenu = { [weak self] in self?.openSearch() }
        if islandOn { island.start() }
        for c in [pet, maestra] { c.live(in: wallpaper.room.geometry, wallpaper.grade) }
        wallpaper.onMood = { [weak self] _ in
            guard let self else { return }
            self.board.light(self.wallpaper.grade)
            for c in [self.pet, self.maestra] { c.live(in: self.wallpaper.room.geometry, self.wallpaper.grade) }
        }
        if petOn { pet.start() }
        if maestraOn { maestra.start() }
        household.mood.lowBattery = !power.state.onAC && power.state.percent <= 20
        household.start()
        if pointerOn { Pointer.put() }
        // macOS may draw its own again after these
        let again: (Notification) -> Void = { [weak self] _ in if self?.pointerOn == true { Pointer.put() } }
        for n in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] { NSWorkspace.shared.notificationCenter.addObserver(forName: n, object: nil, queue: .main, using: again) }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main, using: again)
        takeSearchKey()

        music.onChange = { [weak self] t, isNew in
            guard let self else { return }
            self.island.nowPlaying = t
            self.household.mood.music = t?.playing ?? false
            if isNew { self.island.trackChanged() }
        }
        music.start()

        power.onChange = { [weak self] old, new in
            guard let self else { return }
            self.island.power = new
            self.household.mood.lowBattery = !new.onAC && new.percent <= 20
            if new.onAC && !old.onAC { self.island.showToast(icon: "plug", text: "Ngecas · \(new.percent)%"); self.household.plugged() }
            if !new.onAC && new.percent <= 15 && old.percent > 15 { self.island.showToast(icon: "low", text: "Baterai tinggal \(new.percent)%", seconds: 5) }
        }
        focus.onChange = { [weak self] in self?.island.rowsChanged(); self?.timerOnBoard() }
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

    /// GitHub, the load and the internet for the wall; the last two only while it can be seen.
    private func startWall() {
        github.onChange = { [weak self] d in self?.wallpaper.set(github: d) }
        github.start()
        net.onChange = { [weak self] d in self?.wallpaper.set(ping: d) }
        load.onChange = { [weak self] d in self?.wallpaper.set(load: d) }
        load.onHot = { [weak self] h in self?.household.mood.hot = h }
        wallpaper.onVisible = { [weak self] v in
            guard let self else { return }
            if v { self.net.start(); self.load.start() } else { self.net.stop(); self.load.stop() }
        }
        if wallpaper.visible { net.start(); load.start() }
        // the cats watch Claude work, and hear when a session hands the turn back
        sessions.onWork = { [weak self] busy, done in
            guard let self else { return }
            self.household.mood.claude = busy
            if let done { self.household.handBack(done) }
        }
        sessions.start()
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
    // guardia://pet/try/chase (claude, meal, groom, swat, plug, laser, nap) · guardia://kamar/malam ·
    // guardia://catatan/baru (tutup, or a sticky's number) · guardia://catur (nyala, mati) ·
    // guardia://transkrip (nyala, mati, rekam, stop) · guardia://kursor/off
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
            case "kursor":
                switch parts.dropFirst().first {
                case "on", "nyala": setPointer(true)
                case "off", "mati": setPointer(false)
                default: break
                }
            // a time of day to look at (pagi, siang, sore, malam); anything else follows the clock again
            case "kamar": wallpaper.pinned = parts.dropFirst().first
            case "catatan":
                switch parts.dropFirst().first {
                case "baru": board.new()
                case "tutup": board.stopWriting()
                case .some(let id): board.write(id)
                case nil: island.openNotes()
                }
            case "catur":
                switch parts.dropFirst().first {
                case "nyala": chess.app.start()
                case "mati": chess.app.stop()
                default: if chess.now.known { island.openTool(.chess) }
                }
            case "transkrip":
                switch parts.dropFirst().first {
                case "nyala": transcript.app.start()
                case "mati": transcript.app.stop()
                case "rekam": transcript.app.send("live", true)
                case "stop": transcript.app.send("live", false)
                default: if transcript.now.known { island.openTool(.transcript) }
                }
            case "island":
                switch parts.dropFirst().first {
                case "off": setIsland(false)
                case "close": island.close()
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
            default: break
            }
        }
    }

    private func openSearch(_ text: String = "", list: Launcher.List = .root) {
        if !islandOn { setIsland(true) }
        island.openSearch(text, list: list)
    }

    /// The card on the board: every alarm, and the timer by the time it ends.
    private func alarmRows() -> [AlarmCard.Row] {
        var all = alarms.list.map { ($0.date, AlarmCard.Row(clock: Alarms.clock($0.date), label: $0.label, timer: false)) }
        if let end = focus.end { all.append((end, .init(clock: Alarms.clock(end), label: focus.name, timer: true))) }
        return all.sorted { $0.0 < $1.0 }.map(\.1)
    }
    // the timer speaks every second; the card only changes when it starts, stops or is set again
    private var timerShown: Date?
    private func timerOnBoard() { if focus.end != timerShown { timerShown = focus.end; board.hangings() } }

    /// ⌘Space opens (and closes) the island from anywhere, full-screen apps too. While Spotlight has
    /// it, ⌃Space does, and the island says so once.
    private func takeSearchKey() {
        let taken = Hotkey.takenBySystem(keyCode: kVK_Space, modifiers: cmdKey)
        searchKey = nil
        searchKey = Hotkey(keyCode: kVK_Space, modifiers: taken ? controlKey : cmdKey, id: 1) { [weak self] in
            guard let self else { return }
            if self.island.isOpen { self.island.close() } else { self.openSearch() }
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
            Command(title: "Kursor Maestro", subtitle: pointerOn ? "Menyala" : "Mati, memakai kursor macOS", icon: .cat, keywords: "kursor maestro cursor pointer panah mouse tetikus nyala mati", enter: verb(pointerOn)) { [weak self] in self.map { $0.setPointer(!$0.pointerOn) } },
            Command(title: "Keluar dari Guardia", subtitle: "Kamar, island, dan kucing berhenti sampai login berikutnya", icon: .stop,
                    keywords: "keluar quit tutup guardia matikan", enter: "Keluar") { [weak self] in self?.quit() },
        ]
    }

    private func setPet(_ on: Bool) { petOn = on; on ? pet.start() : pet.stop() }
    private func setMaestra(_ on: Bool) { maestraOn = on; on ? maestra.start() : maestra.stop() }
    private func setPointer(_ on: Bool) {
        let ok = on ? Pointer.put() : Pointer.takeAway()
        pointerOn = on && ok
        if !ok { island.showToast(icon: "cat", text: on ? "Kursor tidak bisa diganti: \(Pointer.problem)" : "Kursor kembali setelah kamu logout", seconds: 6) }
    }
    private func setIsland(_ on: Bool) { islandOn = on; on ? island.start() : island.stop() }
    /// guardia://status writes what each part is doing to ~/.guardia/status.json (for checking from a terminal).
    private func writeStatus() {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".guardia")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let mood = household.mood
        let s: [String: Any] = ["time": ISO8601DateFormatter().string(from: Date()), "pet": pet.debugState, "maestra": maestra.debugState,
                                "household": household.debugState.merging(["mood": ["music": mood.music, "lowBattery": mood.lowBattery,
                                                                                      "hot": mood.hot, "claude": mood.claude]]) { a, _ in a },
                                "wallpaper": wallpaper.debugState, "board": board.debugState,
                                "island": ["running": island.running, "searching": island.searching, "notes": island.editingNotes, "tool": island.tool.map { "\($0)" } ?? "", "resultsMs": island.lastResultsMs], "folders": folderIcons.debugState, "appIcons": iconWatch.debugState,
                                "focus": focusGuard.on, "timer": focus.running, "chess": ["app": "\(chess.now.phase)", "phase": chess.now.state.phase.rawValue], "transcript": ["app": "\(transcript.now.phase)", "recording": transcript.now.state.since != nil], "alarms": alarms.list.count,
                                "pointer": Pointer.debugState, "hotkey": searchKey?.registered ?? false, "hotkeyName": searchKeyName, "search": files.debugState]
        if let d = try? JSONSerialization.data(withJSONObject: s, options: [.prettyPrinted, .sortedKeys]) { try? d.write(to: dir.appendingPathComponent("status.json")) }
    }
    private func quit() { board.stopWriting(); island.close(); notes.flush(); if pointerOn { Pointer.takeAway() }; NSApp.terminate(nil) }
    func applicationWillTerminate(_ note: Notification) { notes.flush() }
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
