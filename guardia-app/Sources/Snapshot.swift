import AppKit

// `Guardia --snapshot <dir>` draws the island in each state and the room at each time of day to
// PNGs, with made-up notes and files, so everything can be looked at without touching the screen.
enum Snapshot {
    static func fill(_ b: Stickies) {
        b.add("# Kuliah\n- {lingkar tebal}revisi bab 3{/}\n- logbook TA\n- slide sidang\nx baca 2 paper\nx daftar wisuda")
        b.add("# Kerja\n- {pink tebal}balas klien\n- deploy server\n- invoice Desember\nx rapat jam 3")
        b.add("# Belanja\n- kopi\n- sabun\n- pakan {biru garis}kucing")
        b.add("# telpon ibu 19.00", colour: "kuning")
        b.add("# ide: grafik lebih besar di slide 4", colour: "krem")
        b.add("# wifi kos:\nmelati-2026", colour: "pink")
    }

    static func run(into dir: String, delegate: AppDelegate) {
        let out = URL(fileURLWithPath: dir)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let isl = delegate.island
        IslandRoot.still = true
        let fake = NowPlaying.Track(source: "Spotify", id: "x", title: "Sampai Jadi Debu", artist: "Banda Neira", playing: true,
                                    duration: 236, position: 81, stamp: Date())
        // files of nobody: what the search shows here is made up
        let home = NSHomeDirectory(), now = Date().timeIntervalSinceReferenceDate, ix = SearchIndex()
        ix.put(home, ["Documents", "Downloads", "Desktop", "Koding"].map { .init(name: $0, enters: true, modified: now) })
        ix.put(home + "/Documents", [.init(name: "TA", enters: true, modified: now), .init(name: "worksheet praktikum.docx", enters: false, modified: now - 3 * 86400)])
        ix.put(home + "/Documents/TA", [.init(name: "Laporan TA bab 3.docx", enters: false, modified: now - 86400), .init(name: "Laporan TA bab 2.docx", enters: false, modified: now - 9 * 86400)])
        ix.put(home + "/Downloads", [.init(name: "laporan praktikum.pdf", enters: false, modified: now - 18 * 86400), .init(name: "data laporan.xlsx", enters: false, modified: now - 40 * 86400)])
        ix.put(home + "/Desktop", [.init(name: "Laporan KP", enters: true, modified: now - 56 * 86400)])
        ix.put(home + "/Koding", [.init(name: "workshop-ui", enters: true, modified: now)])
        delegate.launcher.index = ix
        delegate.launcher.usage = Usage(file: FileManager.default.temporaryDirectory.appendingPathComponent("guardia-snapshot-usage.json"))
        let found = DispatchSemaphore(value: 0)
        delegate.apps.reload { found.signal() }
        while found.wait(timeout: .now()) != .success { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
        delegate.launcher.apps = delegate.apps

        // each state on the grey of a window, so the black edge and its shadow can be seen
        func shot(_ name: String, _ p: IslandController.Preview = .init()) {
            guard let rep = isl.picture(p), let cg = rep.cgImage else { return }
            guard let ctx = CGContext(data: nil, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.setFillColor(NSColor(white: 0.62, alpha: 1).cgColor); ctx.fill(CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            guard let img = ctx.makeImage() else { return }
            try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent("island-\(name).png"))
        }
        // a made-up cover
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let g = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 256, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        g.setFillColor(NSColor.systemTeal.cgColor); g.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        g.setFillColor(NSColor.systemOrange.cgColor); g.fillEllipse(in: CGRect(x: 14, y: 30, width: 36, height: 36))
        g.setFillColor(NSColor.black.cgColor); g.fill(CGRect(x: 0, y: 0, width: 64, height: 18))
        var track = fake
        track.cover = NowPlaying.small(g.makeImage()!)

        isl.nowPlaying = nil
        shot("status")
        shot("status-hover", .init(hover: true))
        isl.nowPlaying = track
        shot("status-music")
        shot("music", .init(hover: true))
        shot("home-music", .init(search: ""))
        delegate.focus.start(minutes: 25)
        shot("status-both")
        shot("home-both", .init(search: "", selected: 2))
        isl.nowPlaying = nil
        shot("status-timer")
        shot("timer", .init(hover: true))
        shot("home-timer", .init(search: ""))
        delegate.focus.stop()
        shot("home", .init(search: ""))
        shot("drop", .init(dropping: 2))
        shot("dragging", .init(search: "laporan", dragging: true))
        shot("search-files", .init(search: "laporan"))
        shot("search-mixed", .init(search: "wo"))
        shot("search-note", .init(search: "beli susu"))
        shot("search-timer", .init(search: "timer 10 masak"))
        shot("search-many", .init(search: "a", selected: 6))
        shot("search-music", .init(search: "putar sheila on 7"))
        shot("search-switches", .init(search: "maes"))
        for (name, list, text) in [("claude", Launcher.List.claude, ""), ("code", .code, ""), ("newfolder", .newFolder, "proyek-baru"), ("timer", .timer, ""),
                                   ("alarm", .alarm, ""), ("alarm-typed", .alarm, "7.30 bangun"), ("focus", .focus, ""), ("shelf", .shelf, "")] {
            shot("list-" + name, .init(search: text, list: list))
        }
        let store = delegate.notes
        shot("notes", .init(note: store.all[0].id))
        shot("notes-short", .init(note: store.all[3].id))
        shot("search-sticky", .init(search: "klien"))
        isl.ring(title: "Alarm 07.30", subtitle: "bangun", action: ("tunda 5 menit", {}), dismiss: {})
        shot("ring")
        isl.endRing()
        isl.showToast(icon: "tray", text: "2 file masuk Laci", expand: true); shot("toast")
        isl.showToast(icon: "plug", text: "Ngecas · 82%"); shot("status-toast")
        isl.endToast()
        chess(delegate, shot)
        transcript(delegate, shot)
        let only = ProcessInfo.processInfo.environment["GUARDIA_SNAPSHOT"]
        if only == "island" { exit(0) }
        rooms(delegate, out)
        if only == "room" { exit(0) }

        // the cats: one frame from each animation on paper, to check how the sheets are sliced
        let picks = [("idle", 0), ("walk", 6), ("tap", 1), ("purr", 3), ("sleep", 0), ("stretch", 5), ("dangle", 2), ("swipe", 3),
                     ("watch", 0), ("meow", 3), ("loaf", 6), ("startle", 2), ("bob", 2), ("flop", 0), ("hot", 1), ("stalk", 2),
                     ("bite", 2), ("beg", 3), ("eat", 2), ("groom", 1)]
        for (file, cat) in [("pet.png", delegate.pet), ("maestra.png", delegate.maestra)] {
            let cats = picks.compactMap { cat.snapshot($0.0, frame: $0.1) }
            guard let c0 = cats.first, let strip = CGContext(data: nil, width: c0.width * 10, height: c0.height * 2, bitsPerComponent: 8, bytesPerRow: 0,
                                                             space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
            strip.setFillColor(NSColor(srgbRed: 0xE9 / 255, green: 0xDF / 255, blue: 0xC8 / 255, alpha: 1).cgColor)
            strip.fill(CGRect(x: 0, y: 0, width: strip.width, height: strip.height))
            for (n, c) in cats.enumerated() { strip.draw(c, in: CGRect(x: (n % 10) * c0.width, y: (1 - n / 10) * c0.height, width: c0.width, height: c0.height)) }
            if let img = strip.makeImage() {
                try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(file))
            }
        }
        // the balloons
        for (n, text) in ["meong! DESKTOP: giliranmu", "lapar…", "MEONG!"].enumerated() {
            if let img = Balloon.image(text) {
                try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent("balloon\(n).png"))
            }
        }

        exit(0)
    }

    /// Chess in everything that can be the matter with it, as its app would tell.
    private static func chess(_ delegate: AppDelegate, _ shot: (String, IslandController.Preview) -> Void) {
        let c = delegate.chess
        func ready(_ change: (inout [String: Any]) -> Void = { _ in }) -> ChessState {
            var m: [String: Any] = ["phase": "ready", "live": true, "permission": true, "side": "white", "over": "", "best": ["piece": "knight", "from": "g1", "to": "f3"], "score": "+1.42",
                                    "reason": "forks king and rook", "arrows": true, "arrowsWork": true, "hints": false, "theme": "chess.com default", "themes": ["chess.com default", "lichess cokelat"],
                                    "options": ["multipv": 2, "threats": true, "evaluation": true, "reasons": true, "marks": false, "line_at_once": false, "line_moves": 4],
                                    "can": ["switchTurn": true, "hint": false, "moves": true, "report": true]]
            change(&m)
            return ChessState(m)
        }
        func page(_ name: String, _ phase: RemoteApp.Phase, _ state: ChessState = .init()) { c.now = .init(phase: phase, state: state); shot("chess-" + name, .init(tool: .chess)) }
        page("off", .off); page("starting", .starting); page("elsewhere", .failed(.elsewhere)); page("silent", .failed(.silent)); page("ended", .failed(.ended))
        page("permission", .on, ready { $0["permission"] = false }); page("no-theme", .on, ready { $0["themes"] = [String]() })
        page("ready", .on, ready())
        page("long", .on, ready { $0["best"] = ["piece": "pawn", "to": "h8", "takes": "rook", "promotes": "queen", "check": true]; $0["score"] = "-12.40"; $0["reason"] = "forks king, 2 rooks and knight"; $0["side"] = "black" })
        page("mate", .on, ready { $0["best"] = ["piece": "queen", "to": "f7", "takes": "pawn", "mate": true]; $0["score"] = "#1"; $0["reason"] = "checkmate" })
        page("hint", .on, ready { $0["best"] = nil; $0["score"] = nil; $0["hints"] = true; $0["hint"] = ["step": 0]; $0["can"] = ["switchTurn": true, "hint": true, "moves": false, "report": true] })
        page("hint-piece", .on, ready { $0["best"] = nil; $0["score"] = nil; $0["hints"] = true; $0["hint"] = ["step": 1, "piece": "knight", "square": "g1"]; $0["can"] = ["switchTurn": true, "hint": true] })
        page("paused", .on, ready { $0["phase"] = "off"; $0["live"] = false; $0["can"] = [:] as [String: Bool] }); page("looking", .on, ready { $0["phase"] = "looking"; $0["can"] = [:] as [String: Bool] })
        page("unreadable", .on, ready { $0["phase"] = "unreadable"; $0["can"] = ["report": true] }); page("stuck", .on, ready { $0["phase"] = "stuck" })
        c.now = .init(phase: .on, state: ready())
        shot("chess-pill", .init()); shot("chess-home", .init(search: "")); shot("chess-search", .init(search: "catur"))
        let song = delegate.island.nowPlaying
        delegate.island.nowPlaying = NowPlaying.Track(source: "Spotify", id: "x", title: "Sampai Jadi Debu", artist: "Banda Neira", playing: true, duration: 236, position: 81, stamp: Date())
        shot("chess-pill-music", .init())
        delegate.focus.start(minutes: 25); shot("chess-pill-timer", .init()); delegate.focus.stop()
        delegate.island.nowPlaying = song
        c.now = .init()
    }

    /// The transcript, the same way.
    private static func transcript(_ delegate: AppDelegate, _ shot: (String, IslandController.Preview) -> Void) {
        let t = delegate.transcript
        func state(_ change: (inout [String: Any]) -> Void = { _ in }) -> TranscriptState {
            var m: [String: Any] = ["recording": false, "online": true, "helps": true, "microphone": true, "captions": true, "app": "com.hnc.Discord", "appName": "Discord",
                                    "language": "automatic", "translate": "indonesian", "translateAll": false, "last": true]
            change(&m)
            return TranscriptState(m)
        }
        let live: (inout [String: Any]) -> Void = { $0["recording"] = true; $0["seconds"] = 724.2; $0["said"] = "…yang kemarin itu belum selesai, jadi demonya kita pindah ke hari Kamis ya, sekalian sama revisi yang diminta klien" }
        func page(_ name: String, _ phase: RemoteApp.Phase, _ state: TranscriptState = .init()) { t.now = .init(phase: phase, state: state); shot("transcript-" + name, .init(tool: .transcript)) }
        page("off", .off); page("failed", .failed(.ended))
        page("idle", .on, state()); page("live", .on, state(live)); page("work", .on, state { $0["work"] = ["kind": "text", "progress": 0.45] })
        page("away", .on, state { $0["online"] = false; $0["trouble"] = "away"; $0["app"] = nil; $0["appName"] = nil; $0["translate"] = "off" })
        page("live-away", .on, state { live(&$0); $0["online"] = false; $0["helps"] = false })
        page("sound", .on, state { $0["trouble"] = "sound" }); page("microphone", .on, state { $0["trouble"] = "microphone" }); page("key", .on, state { $0["trouble"] = "key"; $0["online"] = false })
        t.now = .init(phase: .on, state: state(live))
        shot("transcript-pill", .init()); shot("transcript-hover", .init(hover: true)); shot("transcript-search", .init(search: "rekam"))
        let isl = delegate.island, song = isl.nowPlaying
        isl.nowPlaying = NowPlaying.Track(source: "Spotify", id: "x", title: "Sampai Jadi Debu", artist: "Banda Neira", playing: true, duration: 236, position: 81, stamp: Date())
        shot("transcript-pill-music", .init()); shot("transcript-home", .init(search: ""))
        delegate.focus.start(minutes: 25); shot("transcript-pill-timer", .init()); shot("transcript-home-timer", .init(search: "")); delegate.focus.stop()
        isl.nowPlaying = song
        shot("transcript-timers", .init(search: "", list: .timer))
        t.now = .init()
    }

    private static func save(_ img: CGImage?, _ url: URL) {
        guard let img else { return }
        try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: url)
    }

    /// The room at each time of day, with the stickies and the cats on it, and one with a full board.
    private static func rooms(_ delegate: AppDelegate, _ out: URL) {
        let room = delegate.wallpaper.room, few = delegate.notes
        let many = Stickies(dir: FileManager.default.temporaryDirectory.appendingPathComponent("guardia-snapshot-penuh-\(getpid())"), old: nil)
        fill(many)
        many.add("# Skripsi\n" + (1...14).map { "- bagian \($0) yang masih harus dibaca lagi" }.joined(separator: "\n"))
        for (n, t) in ["Ide", "Kos", "Film"].enumerated() { many.add("# \(t)\n- satu\n- dua" + (n == 1 ? "\n- tiga\n- empat\n- lima" : "")) }
        for t in ["beli lampu", "{pink besar}UTS JUMAT", "kunci di\nlaci atas", "parkir B2"] { many.add("# " + t) }
        let empty = Stickies(dir: FileManager.default.temporaryDirectory.appendingPathComponent("guardia-snapshot-kosong-\(getpid())"), old: nil)
        let some = Stickies(dir: FileManager.default.temporaryDirectory.appendingPathComponent("guardia-snapshot-empat-\(getpid())"), old: nil)
        for t in ["# Kuliah\n- revisi bab 3", "# Belanja\n- kopi\n- sabun", "# telpon ibu 19.00", "# Ide\n- grafik lebih besar"] { some.add(t) }
        for (name, mood, notes) in room.moods.map({ ($0.name, $0, $0.name == "pagi" ? some : few) }) + [("penuh", room.moods[2], many), ("kosong", room.moods[1], empty)] {
            save(picture(room, mood, notes, delegate), out.appendingPathComponent("kamar-\(name).png"))
        }
        // a sticky that is being written on, one of each kind
        for (name, id) in [("menulis", few.all[0].id), ("menulis-pendek", few.all[3].id), ("menulis-baru", few.add().id)] {
            save(writing(room, room.moods[2], few, id), out.appendingPathComponent("papan-\(name).png"))
        }
        for s in [many, empty, some] { try? FileManager.default.removeItem(at: s.dir) }
    }

    /// The board as its own window shows it, off the screen, with the keyboard nowhere near it.
    private static func writing(_ room: Room, _ mood: Room.Mood, _ notes: Stickies, _ id: String) -> CGImage? {
        let board = BoardController(store: notes, room: room, grade: Grade(room, mood: mood)), v = BoardView(board), a = BoardView.area, k: CGFloat = 2
        v.frame = CGRect(origin: .zero, size: a.size)
        let w = NSWindow(contentRect: v.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        w.contentView = v
        v.reload(animated: false)
        v.write(id)
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        v.displayIfNeeded()
        guard let c = CGContext(data: nil, width: Int(a.width * k), height: Int(a.height * k), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let src = CGImageSourceCreateWithURL(WallpaperController.resources.appendingPathComponent(mood.name + ".jpg") as CFURL, nil), let wall = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        c.draw(wall, in: CGRect(x: -a.minX * k, y: a.maxY * k - room.geometry.height * k, width: room.geometry.width * k, height: room.geometry.height * k))
        // the view counts down from its top, a picture up from its bottom
        c.translateBy(x: 0, y: a.height * k); c.scaleBy(x: k, y: -k)
        v.layer?.render(in: c)
        return c.makeImage()
    }

    private static func picture(_ room: Room, _ mood: Room.Mood, _ notes: Stickies, _ delegate: AppDelegate) -> CGImage? {
        let g = room.geometry, k: CGFloat = 2, grade = Grade(room, mood: mood), W = Int(g.width * k), H = Int(g.height * k)
        guard let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        func put(_ img: CGImage?, _ r: CGRect, _ lean: CGFloat = 0) {
            guard let img else { return }
            c.saveGState()
            c.translateBy(x: r.midX * k, y: CGFloat(H) - r.midY * k); c.rotate(by: -lean)
            c.draw(img, in: CGRect(x: -r.width * k / 2, y: -r.height * k / 2, width: r.width * k, height: r.height * k))
            c.restoreGState()
        }
        let src = CGImageSourceCreateWithURL(WallpaperController.resources.appendingPathComponent(mood.name + ".jpg") as CFURL, nil)
        put(src.flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }, CGRect(x: 0, y: 0, width: g.width, height: g.height))
        let p = RoomPicture(room: room, grade: grade), lv = (0..<17).map { i in (0..<7).map { j in i == 16 && j > 3 ? -1 : j % 6 == 0 ? 0 : (i * 5 + j * 3) % 5 } }
        put(p.github(.init(weeks: lv, months: ["Sep", "", "", "", "Okt", "", "", "", "Nov", "", "", "", "", "Des", "", "", ""], streak: 14), scale: k), p.frame(.github))
        put(p.dial(.cpu, 0.24, "24%", scale: k), p.frame(.cpu))
        put(p.dial(.ram, 0.62, "6,2 GB", scale: k), p.frame(.ram))
        let ms: [Double?] = [22, 19, 24, 31, 18, 20, 125, 26, 21, 30, 23, nil, 20, 60, 24, 22, 18, 21, 25, 23]
        put(p.ping(.init(history: ms, line: .fast), scale: k), p.frame(.ping))
        // the board through its own window, off the screen
        let board = BoardController(store: notes, room: room, grade: grade), v = BoardView(board)
        board.photos = delegate.photos
        board.alarms = { [.init(clock: "06.30", label: "bangun", timer: false), .init(clock: "14.52", label: "masak nasi", timer: true), .init(clock: "19.00", label: "telpon ibu di rumah", timer: false)] }
        v.frame = CGRect(origin: .zero, size: BoardView.area.size)
        v.reload(animated: false)
        for (img, r, lean) in v.pictures { put(img, r, lean) }
        for (cat, x, pose) in [(delegate.pet, 500.0, "idle"), (delegate.maestra, Double(g.bed.x), "sleep")] {
            cat.live(in: g, grade)
            let s = cat.size, floor = pose == "sleep" ? g.bed.floor : g.floor
            put(cat.snapshot(pose, frame: 0), CGRect(x: x - s.width / 2, y: floor - s.height * 150 / 160, width: s.width, height: s.height))
        }
        return c.makeImage()
    }
}
