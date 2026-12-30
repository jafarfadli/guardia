import AppKit

// What the island can do. The home page has eight tiles; some open a list that asks for one thing:
// a folder in ~/Koding (or a name for a new one), minutes, or a clock time. Typing on the home page
// gives one list of apps, files, folders and commands, best first.
struct Command {
    enum Icon { case terminal, code, music, next, prev, folder, timer, alarm, focus, cat, search, star, stop, home, notes, tray, app, lock, photo, chess, transcript, record, mark }
    var title: String
    var subtitle: String = ""
    var icon: Icon
    var keywords: String = ""
    var enter = "Jalankan"            // what ↵ does, written below the list
    var hint: String = ""             // at the right of the row: a key, or a count on a tile
    var alt: (() -> Void)? = nil      // ⌘↵ …
    var altLabel = ""                 // … and what it does
    var keepOpen = false              // rows that open a list
    var files: [URL] = []             // the row's own files: dragged out, "Buka dengan", copy path
    var folder = false                // the file is a folder
    var fromShelf = false             // a row of Laci: dragged out, it leaves the drawer
    var id: String? = nil             // remembered as opened: "file:/…", "app:/…", "cmd:…"
    var run: () -> Void
}

final class Launcher {
    enum List { case root, claude, code, newFolder, shelf, timer, alarm, focus }
    private(set) var list: List = .root
    var fill: ((String) -> Void)?
    var onList: ((List) -> Void)?
    var notes: Stickies?
    /// The notes page, on this sticky or on any.
    var openNotes: ((String?) -> Void)?
    var shelf: Shelf?
    var photos: Photos?
    var chess: Chess?
    var openChess: (() -> Void)?
    var transcript: Transcript?
    var openTranscript: (() -> Void)?
    /// The names of files and apps, and what was opened before.
    var index: SearchIndex?
    var apps: AppList?
    var usage = Usage()
    /// Guarded folders macOS keeps closed to Guardia.
    var refused: () -> [String] = { [] }
    var waiting: () -> [String] = { [] }

    private let music: NowPlaying
    private let timer: FocusTimer
    private let alarms: Alarms
    private let focus: FocusGuard
    private let pet: PetController
    /// Maestro, Maestra and quitting: on and off from the search.
    var switches: (() -> [Command])?
    let favorites = Favorites()

    init(music: NowPlaying, timer: FocusTimer, alarms: Alarms, focus: FocusGuard, pet: PetController) {
        self.music = music; self.timer = timer; self.alarms = alarms; self.focus = focus; self.pet = pet
    }

    func enter(_ l: List) { list = l; onList?(l) }

    func stopTimer() { focus.end(); timer.stop() }

    // what the island shows for each list
    var crumb: String? {
        switch list {
        case .root: return nil
        case .claude: return "Claude Code"
        case .code: return "VS Code"
        case .newFolder: return "Folder baru"
        case .shelf: return "Laci"
        case .timer: return "Timer"
        case .alarm: return "Alarm"
        case .focus: return "Fokus"
        }
    }
    var placeholder: String {
        switch list {
        case .root: return "Cari aplikasi, file, atau perintah"
        case .claude, .code: return "Pilih folder di Koding"
        case .newFolder: return "Nama folder baru di Koding"
        case .shelf: return "Cari di laci"
        case .timer: return "Berapa menit? Misal 10 atau 10 masak"
        case .alarm: return "Jam berapa? Misal 6.30 atau 7.30 bangun"
        case .focus: return "Berapa menit? Misal 25"
        }
    }
    /// What an empty list says.
    var empty: String {
        switch list {
        case .shelf: return "Laci kosong. Seret file ke island untuk menaruhnya di sini."
        case .newFolder: return "Ketik nama folder, lalu tekan return."
        case .alarm: return "Ketik jamnya, misalnya 6.30"
        case .timer, .focus: return "Ketik jumlah menit"
        default: return "Tidak ada yang cocok"
        }
    }
    /// Lists that hold files say they can be dragged.
    static let columns = 4

    func results(_ raw: String) -> [Command] {
        let text = raw.trimmingCharacters(in: .whitespaces)
        let q = Launcher.fold(text)
        switch list {
        case .root: return q.isEmpty ? home() : typed(q, raw: text)
        case .claude: return filter(folderRows(claude: true), q)
        case .code: return filter(folderRows(claude: false), q)
        case .newFolder: return newFolderRows(text)
        case .shelf: return shelfRows(q)
        case .timer: return timerRows(q)
        case .alarm: return alarmRows(q)
        case .focus: return focusRows(q)
        }
    }

    // ------------------------------------------------------------------ the home page
    /// The tiles, always the same eight in the same places. Where the other apps are installed, chess has
    /// Spotify's (a song that plays has its own card, and its commands are found by typing) and the
    /// transcript has that of the alarm, which moves in with the timer.
    private func home() -> [Command] {
        let inShelf = shelf?.count ?? 0
        return [
            Command(title: "Catatan", icon: .notes, keepOpen: true) { [weak self] in self?.openNotes?(nil) },
            Command(title: "Laci", icon: .tray, hint: inShelf > 0 ? "\(inShelf)" : "", keepOpen: true) { [weak self] in self?.enter(.shelf) },
            Command(title: "Claude Code", icon: .terminal, keepOpen: true) { [weak self] in self?.enter(.claude) },
            Command(title: "VS Code", icon: .code, keepOpen: true) { [weak self] in self?.enter(.code) },
            Command(title: talks ? "Timer & alarm" : "Timer", icon: .timer, hint: talks ? alarmCount : "", keepOpen: true) { [weak self] in self?.enter(.timer) },
            talks ? Command(title: "Transkrip", icon: .transcript, hint: transcript?.now.state.since != nil ? "merekam" : "", keepOpen: true) { [weak self] in self?.openTranscript?() }
                : Command(title: "Alarm", icon: .alarm, hint: alarmCount, keepOpen: true) { [weak self] in self?.enter(.alarm) },
            Command(title: "Fokus", icon: .focus, hint: focus.on ? "aktif" : "", keepOpen: true) { [weak self] in self?.enter(.focus) },
            chess?.now.known == true
                ? Command(title: "Catur", icon: .chess, hint: chess?.now.phase == .on ? "aktif" : "", keepOpen: true) { [weak self] in self?.openChess?() }
                : Command(title: "Spotify", icon: .music) { Launcher.openApp("com.spotify.client") },
        ]
    }

    private var talks: Bool { transcript?.now.known == true }
    private var alarmCount: String { alarms.list.isEmpty ? "" : "\(alarms.list.count)" }

    private static func openApp(_ id: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
        FileActions.open([url])
    }

    // ------------------------------------------------------------------ typing
    /// Everything that can be done by name, whatever page it lives on.
    private func commands() -> [Command] {
        var rows: [Command] = []
        if let t = music.track {
            rows.append(Command(title: t.playing ? "Jeda lagu" : "Lanjutkan lagu", subtitle: "\(t.title) · \(t.artist)", icon: .music,
                                keywords: "spotify musik lagu putar play pause jeda") { [weak self] in self?.music.playPause() })
            rows.append(Command(title: "Lagu berikutnya", icon: .next, keywords: "next skip lagu spotify musik") { [weak self] in self?.music.next() })
            rows.append(Command(title: "Lagu sebelumnya", icon: .prev, keywords: "previous prev lagu spotify musik") { [weak self] in self?.music.previous() })
        } else {
            rows.append(Command(title: "Putar Spotify", subtitle: "Melanjutkan lagu terakhir", icon: .music, keywords: "spotify musik lagu putar play") { [weak self] in self?.music.play() })
        }
        if timer.running {
            rows.append(Command(title: "Hentikan \(timer.name)", subtitle: "\(Launcher.clock(timer.remaining)) lagi", icon: .stop,
                                keywords: "stop hentikan berhenti batal timer fokus") { [weak self] in self?.stopTimer() })
        } else if focus.on {
            rows.append(Command(title: "Matikan mode fokus", icon: .stop, keywords: "fokus focus stop matikan berhenti") { [weak self] in self?.focus.end() })
        }
        rows.append(Command(title: "Claude Code", subtitle: "Pilih folder, lalu Claude mulai di terminal baru", icon: .terminal, keywords: "claude code cc terminal ghostty ai baru new",
                            enter: "Pilih folder", keepOpen: true) { [weak self] in self?.enter(.claude) })
        rows.append(Command(title: "Folder di Koding", subtitle: "Buka di VS Code", icon: .code, keywords: "vscode visual studio code editor project proyek buka open koding",
                            enter: "Pilih folder", keepOpen: true) { [weak self] in self?.enter(.code) })
        rows.append(Command(title: "Folder baru di Koding", subtitle: "Dibuat lalu dibuka di VS Code", icon: .folder, keywords: "baru new folder buat bikin proyek project",
                            enter: "Beri nama", keepOpen: true) { [weak self] in self?.enter(.newFolder) })
        rows.append(Command(title: "Catatan", subtitle: "Sticky notes di papan", icon: .notes, keywords: "catatan notes note todo tulis papan sticky daftar", enter: "Buka", keepOpen: true) { [weak self] in self?.openNotes?(nil) })
        if let p = photos {
            rows.append(Command(title: "Foto di papan", subtitle: "Pilih foto untuk digantung", icon: .photo, keywords: "foto photo gambar papan gantung pasang bingkai polaroid dekorasi", enter: "Pilih foto") { p.choose(p.free) })
        }
        rows.append(Command(title: "Laci", subtitle: "Tempat menaruh file sementara", icon: .tray, keywords: "laci file taruh simpan sementara drop shelf ambil pindah",
                            enter: "Buka", keepOpen: true) { [weak self] in self?.enter(.shelf) })
        rows.append(Command(title: "Timer", subtitle: "Hitung mundur dalam menit", icon: .timer, keywords: "timer hitung mundur menit pengingat", enter: "Buka", keepOpen: true) { [weak self] in self?.enter(.timer) })
        rows.append(Command(title: "Alarm", subtitle: "Berbunyi pada jam tertentu", icon: .alarm, keywords: "alarm bangun jam pengingat", enter: "Buka", keepOpen: true) { [weak self] in self?.enter(.alarm) })
        if let t = transcript, t.now.known {
            if t.now.phase == .on {
                let on = t.now.state.since != nil
                rows.append(Command(title: on ? "Hentikan rekaman" : "Rekam transkrip", subtitle: on ? "Teks akhirnya menyusul" : "Suara Mac dan mikrofon jadi teks", icon: on ? .stop : .record, keywords: "rekam transkrip record transcript meeting rapat catat suara mulai stop berhenti", enter: on ? "Hentikan" : "Rekam") { t.app.send("live", !on) })
                if on { rows.append(Command(title: "Tandai momen ini", subtitle: "Di transkrip yang sedang direkam", icon: .mark, keywords: "tandai momen mark transkrip", enter: "Tandai") { t.app.send("mark") }) }
                if t.now.state.last { rows.append(Command(title: "Transkrip terakhir", icon: .transcript, keywords: "transkrip terakhir buka last transcript", enter: "Buka") { t.app.send("last") }) }
            }
            rows.append(Command(title: "Transkrip", subtitle: "Mikrofon, teks di layar, bahasa, terjemahan", icon: .transcript, keywords: "transkrip transcript rekam caption teks terjemahan", enter: "Buka", keepOpen: true) { [weak self] in self?.openTranscript?() })
        }
        if let c = chess, c.now.known {
            rows.append(Command(title: "Catur", subtitle: c.now.phase == .on ? ChessText.status(c.now.state).0 : "Analisis papan di layar, dari Stockfish", icon: .chess, keywords: "catur chess stockfish papan analisis puzzle langkah", enter: "Buka", keepOpen: true) { [weak self] in self?.openChess?() })
            if c.now.runs { rows.append(Command(title: "Matikan catur", icon: .stop, keywords: "matikan catur chess stop tutup berhenti", enter: "Matikan") { c.app.stop() }) }
        }
        if !focus.on {
            rows.append(Command(title: "Mode fokus", subtitle: Launcher.focusText, icon: .focus, keywords: "fokus focus mode kerja belajar", enter: "Buka", keepOpen: true) { [weak self] in self?.enter(.focus) })
        }
        for f in favorites.items {
            rows.append(Command(title: "Putar \(f.name)", subtitle: "Favorit Spotify", icon: .star, keywords: "spotify putar play playlist favorit \(f.name)", enter: "Putar",
                                alt: { [weak self] in self?.favorites.remove(f.uri) }, altLabel: "Hapus favorit") { [weak self] in self?.music.play(uri: f.uri) })
        }
        rows += switches?() ?? []
        if let repo = AppIcons.repo {
            // looks at every app on disk: once a minute is enough while typing
            if Date().timeIntervalSince(lostIcons.at) > 60 { lostIcons = (Date(), AppIcons.missing().count) }
            let lost = lostIcons.count
            rows.append(Command(title: "Pasang ulang ikon app", subtitle: lost == 0 ? "Ikon kertas untuk app-app kamu" : "\(lost) ikon hilang setelah app diperbarui",
                                icon: .star, keywords: "ikon icon app pasang ulang dock") { Projects.terminal(in: repo, run: "./scripts/app-icons.sh apply") })
        }
        return rows
    }
    private var lostIcons = (at: Date.distantPast, count: 0)
    private static let focusText = "Maestro menjaga Chrome dari Instagram, TikTok, YouTube, X"

    private func typed(_ q: String, raw: String) -> [Command] {
        var top: [Command] = []
        if let uri = Favorites.uri(from: raw) {
            top.append(Command(title: "Simpan ke favorit Spotify", subtitle: uri, icon: .star, enter: "Simpan") { [weak self] in self?.favorites.add(uri) })
        }
        // whole phrases: "timer 10", "alarm 7.30 bangun", "fokus 50"
        let words = q.split(separator: " ").map(String.init)
        let first = words.first ?? "", rest = words.dropFirst().joined(separator: " ")
        if first == "timer", let t = Launcher.minutes(rest) { top.append(timerRow(t.minutes, t.label)) }
        if first == "alarm", let a = Launcher.clockTime(rest) { top.append(alarmRow(a.hour, a.minute, a.label)) }
        if first == "fokus" || first == "focus", let f = Launcher.minutes(rest), f.label.isEmpty { top.append(focusRow(f.minutes)) }

        let w = Match.words(q)
        var found: [(Double, Command)] = []
        // commands: by title, or by the other words they go by
        for var c in commands() {
            let title = Match.bytes(c.title).withUnsafeBufferPointer { Match.score(w, name: $0, loose: true) }
            let other = Match.bytes(c.title + " " + c.keywords).withUnsafeBufferPointer { Match.score(w, name: $0) }.map { $0 * 0.6 }
            guard let s = [title, other].compactMap({ $0 }).max() else { continue }
            // "Putar X" changes its title with what's playing; the icon and the first keyword stay
            let id = "cmd:" + (c.keywords.isEmpty ? c.title : c.keywords)
            c.id = id
            found.append((s + 6 + usage.boost(id), c))
        }
        // stickies: by name, or by a word written on them
        for n in notes?.all ?? [] where !n.blank {
            let lines = NoteLines.parse(n.text).map(\.words).filter { !$0.isEmpty }
            let name = Match.bytes(n.name).withUnsafeBufferPointer { Match.score(w, name: $0) }
            let inside = q.count < 3 ? nil : lines.compactMap { l in Match.bytes(l).withUnsafeBufferPointer { Match.score(w, name: $0) }.map { ($0 * 0.55, l) } }.max { $0.0 < $1.0 }
            guard let s = [name, inside?.0].compactMap({ $0 }).max() else { continue }
            let hit = name == nil ? inside!.1 : lines.dropFirst().prefix(3).joined(separator: ", ")
            found.append((s + 8, Command(title: n.name, subtitle: "Sticky" + (hit.isEmpty || hit == n.name ? "" : " · " + hit), icon: .notes, enter: "Buka", keepOpen: true) { [weak self] in self?.openNotes?(n.id) }))
        }
        for (a, s) in apps?.find(w) ?? [] {
            let id = "app:" + a.url.path
            // more than a file can gain by being new, so an app comes first when both fit as well
            found.append((s + 24 + usage.boost(id), Command(title: a.name, subtitle: "Aplikasi", icon: .app, enter: "Buka", files: [a.url], id: id) { FileActions.open([a.url]) }))
        }
        let koding = Projects.koding.path
        for h in index?.find(q, limit: 14, boosts: usage.boosts(prefix: "file:")) ?? [] {
            // the apps in ~/Applications are in the list of apps already
            if h.name.hasSuffix(".app"), h.path.hasPrefix(NSHomeDirectory() + "/Applications/") { continue }
            let url = URL(fileURLWithPath: h.path, isDirectory: h.kind == .folder)
            let project = h.kind == .folder && (h.path as NSString).deletingLastPathComponent == koding
            found.append((h.score + (project ? 8 : 0), Command(title: h.name, subtitle: FileActions.place(h.path) + (h.kind == .folder ? "" : " · " + FileActions.when(h.modified)), icon: .folder,
                                                               enter: project ? "Buka di VS Code" : "Buka", files: [url], folder: h.kind == .folder, id: "file:" + h.path) {
                if project { Projects.openInCode(.init(name: h.name, url: url)) } else { FileActions.open([url]) }
            }))
        }
        if ["claude", "cc"].contains(first), !rest.isEmpty {
            for p in Projects.all() where Match.score(rest, p.name) != nil {
                top.append(Command(title: "Claude Code di \(p.name)", subtitle: Launcher.tilde(p.url), icon: .terminal) { Projects.claude(in: p.url) })
            }
        }
        var out = top + found.enumerated().sorted { $0.element.0 != $1.element.0 ? $0.element.0 > $1.element.0 : $0.offset < $1.offset }.prefix(max(4, 11 - top.count)).map(\.element.1)

        // the ways out for a text that isn't the name of anything
        if notes != nil, top.isEmpty {
            out.append(Command(title: "Catat “\(raw)”", subtitle: "Jadi sticky di papan", icon: .notes, enter: "Catat", hint: "⌘N") { [weak self] in self?.addNote(raw) })
        }
        if q.count >= 2, top.isEmpty {
            let lead = ["putar", "play", "lagu", "spotify"].contains(first)
            let song = Launcher.strip(raw, prefixes: ["putar", "play", "lagu", "spotify", "cari"])
            let row = Command(title: "Cari “\(song)” di Spotify", subtitle: "Hasilnya terbuka di Spotify", icon: .search, enter: "Cari") { [weak self] in self?.music.search(song) }
            if !song.isEmpty { if lead { out.insert(row, at: 0) } else { out.append(row) } }
        }
        let asked = waiting()
        if !asked.isEmpty, q.count >= 2 {
            out.append(Command(title: "\(asked.joined(separator: ", ")) belum ikut dicari", subtitle: "Jawab dulu pertanyaan izin dari macOS di layar", icon: .lock, enter: "Tutup") {})
        }
        let closed = refused()
        if !closed.isEmpty, q.count >= 2 {
            out.append(Command(title: "\(closed.joined(separator: ", ")) belum ikut dicari", subtitle: "Izinkan Guardia di System Settings › Files & Folders", icon: .lock, enter: "Buka pengaturan") {
                if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders") { NSWorkspace.shared.open(u) }
            })
        }
        return out
    }

    /// ⌘N: what was typed becomes a sticky on the board.
    var onNoted: (() -> Void)?
    func addNote(_ text: String) {
        guard let notes, !text.isEmpty, !notes.full else { return }
        notes.add("# " + text)
        onNoted?()
    }

    func used(_ c: Command) { if let id = c.id { usage.used(id) } }

    // ------------------------------------------------------------------ folders
    private func folderRows(claude: Bool) -> [Command] {
        var rows: [Command] = []
        if claude {
            let home = FileManager.default.homeDirectoryForCurrentUser
            rows.append(Command(title: "Folder rumah", subtitle: "~", icon: .home, keywords: "home rumah ~", enter: "Mulai Claude") { Projects.claude(in: home) })
        }
        if !claude {
            rows.append(Command(title: "Folder baru…", subtitle: "Dibuat di Koding lalu dibuka", icon: .folder,
                                keywords: "baru new folder buat bikin proyek project", enter: "Beri nama", keepOpen: true) { [weak self] in self?.enter(.newFolder) })
        }
        for p in Projects.all() {
            if claude {
                rows.append(Command(title: p.name, subtitle: Launcher.tilde(p.url), icon: .folder, enter: "Mulai Claude", files: [p.url], folder: true) { Projects.claude(in: p.url) })
            } else {
                rows.append(Command(title: p.name, subtitle: Launcher.tilde(p.url), icon: .folder, enter: "Buka di VS Code", alt: { Projects.claude(in: p.url) }, altLabel: "Claude Code",
                                    files: [p.url], folder: true) { Projects.openInCode(p) })
            }
        }
        return rows
    }

    private func shelfRows(_ q: String) -> [Command] {
        guard let shelf else { return [] }
        let urls = shelf.urls
        let rows = urls.map { url in
            Command(title: url.lastPathComponent, subtitle: FileActions.place(url.path), icon: .tray, enter: "Buka", alt: { [weak shelf] in shelf?.remove([url]) }, altLabel: "Keluarkan",
                    files: [url], folder: url.hasDirectoryPath, fromShelf: true) { FileActions.open([url]) }
        }
        guard q.isEmpty, urls.count > 1 else { return filter(rows, q) }
        // all of them in one drag, and a way to empty the drawer
        return [Command(title: "Semua \(urls.count) file", subtitle: "Seret baris ini untuk mengambil semuanya sekaligus", icon: .tray, enter: "Buka semua", alt: { [weak shelf] in shelf?.clear() }, altLabel: "Kosongkan laci",
                        files: urls, fromShelf: true) { FileActions.open(urls) }] + rows
    }

    private func newFolderRows(_ raw: String) -> [Command] {
        let name = raw.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return [] }
        guard !name.contains("/"), !name.contains(":"), !name.hasPrefix("."), name.count <= 100 else {
            return [Command(title: "Nama ini tidak bisa dipakai", subtitle: "Tanpa / atau :, dan tidak diawali titik", icon: .stop, enter: "", keepOpen: true) {}]
        }
        let url = Projects.koding.appendingPathComponent(name)
        let p = Projects.Project(name: name, url: url)
        if FileManager.default.fileExists(atPath: url.path) {
            return [Command(title: "“\(name)” sudah ada", subtitle: "Buka saja di VS Code", icon: .folder, enter: "Buka di VS Code",
                            alt: { Projects.claude(in: url) }, altLabel: "Claude Code") { Projects.openInCode(p) }]
        }
        let make = { (then: () -> Void) in
            if (try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)) != nil { then() }
        }
        return [Command(title: "Buat “\(name)”", subtitle: Launcher.tilde(url), icon: .folder, enter: "Buat, buka di VS Code",
                        alt: { make { Projects.claude(in: url) } }, altLabel: "Buat, mulai Claude") { make { Projects.openInCode(p) } }]
    }

    private func filter(_ rows: [Command], _ q: String) -> [Command] {
        if q.isEmpty { return rows }
        let w = Match.words(q)
        return rows.enumerated().compactMap { i, c in
            let title = Match.bytes(c.title).withUnsafeBufferPointer { Match.score(w, name: $0, loose: true) }
            let other = Match.bytes(c.title + " " + c.keywords).withUnsafeBufferPointer { Match.score(w, name: $0) }.map { $0 * 0.6 }
            return [title, other].compactMap { $0 }.max().map { ($0 - Double(i) * 0.001, c) }
        }.sorted { $0.0 > $1.0 }.map { $0.1 }
    }

    // ------------------------------------------------------------------ timer, alarm, focus
    private func timerRow(_ m: Int, _ label: String) -> Command {
        Command(title: "Timer \(m) menit" + (label.isEmpty ? "" : " · \(label)"), subtitle: "Berbunyi saat selesai", icon: .timer, enter: "Mulai") { [weak self] in
            self?.timer.start(seconds: Double(m) * 60, kind: .timer, label: label)
        }
    }

    private func alarmRow(_ h: Int, _ m: Int, _ label: String) -> Command {
        Command(title: "Alarm \(String(format: "%02d.%02d", h, m))" + (label.isEmpty ? "" : " · \(label)"), subtitle: Alarms.when(hour: h, minute: m).capitalizedFirst, icon: .alarm, enter: "Pasang") { [weak self] in
            self?.alarms.add(hour: h, minute: m, label: label)
        }
    }

    private func focusRow(_ m: Int) -> Command {
        Command(title: "Fokus \(m) menit", subtitle: Launcher.focusText, icon: .focus, enter: "Mulai") { [weak self] in
            self?.focus.begin(minutes: m)
        }
    }

    private func timerRows(_ q: String) -> [Command] {
        var rows: [Command] = []
        if let t = Launcher.minutes(q) { rows.append(timerRow(t.minutes, t.label)) }
        if timer.running {
            rows.append(Command(title: "Hentikan \(timer.name)", subtitle: "\(Launcher.clock(timer.remaining)) lagi", icon: .stop, enter: "Hentikan") { [weak self] in self?.stopTimer() })
        }
        if q.isEmpty {
            for m in talks ? [5, 10, 15, 25, 45, 60] : [5, 10, 15, 25, 30, 45, 60] { rows.append(timerRow(m, "")) }
            if talks { rows.append(Command(title: "Alarm", subtitle: "Berbunyi pada jam tertentu", icon: .alarm, enter: "Buka", hint: alarmCount, keepOpen: true) { [weak self] in self?.enter(.alarm) }) }
        }
        return rows
    }

    private func alarmRows(_ q: String) -> [Command] {
        var rows: [Command] = []
        if let a = Launcher.clockTime(q) { rows.append(alarmRow(a.hour, a.minute, a.label)) }
        for a in alarms.list {
            rows.append(Command(title: "Hapus alarm \(Alarms.clock(a.date))" + (a.label.isEmpty ? "" : " · \(a.label)"), subtitle: "Berbunyi " + Alarms.day(a.date), icon: .stop, enter: "Hapus") { [weak self] in
                self?.alarms.remove(a.id)
            })
        }
        return rows
    }

    private func focusRows(_ q: String) -> [Command] {
        var rows: [Command] = []
        if let f = Launcher.minutes(q), f.label.isEmpty { rows.append(focusRow(f.minutes)) }
        if focus.on { rows.append(Command(title: "Matikan mode fokus", icon: .stop, enter: "Matikan") { [weak self] in self?.focus.end() }) }
        if q.isEmpty { for m in [25, 50, 90] { rows.append(focusRow(m)) } }
        return rows
    }

    // ------------------------------------------------------------------ matching
    static func fold(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased() }

    private static func strip(_ raw: String, prefixes: [String]) -> String {
        var words = raw.split(separator: " ").map(String.init)
        while let f = words.first, prefixes.contains(fold(f)) { words.removeFirst() }
        return words.joined(separator: " ")
    }

    // ------------------------------------------------------------------ the one thing each list asks for
    /// Minutes, with anything after them as a label: "10", "10 menit", "25 masak".
    static func minutes(_ q: String) -> (minutes: Int, label: String)? {
        guard let re = try? NSRegularExpression(pattern: "^(\\d{1,3})\\s*(?:(?:m|mnt|menit)(?![a-z]))?\\s*(.*)$"),
              let m = re.firstMatch(in: q, range: NSRange(q.startIndex..., in: q)),
              let r1 = Range(m.range(at: 1), in: q), let n = Int(q[r1]), n >= 1, n <= 600 else { return nil }
        let label = Range(m.range(at: 2), in: q).map { String(q[$0]).trimmingCharacters(in: .whitespaces) } ?? ""
        return (n, label)
    }

    /// A clock time, with anything after it as a label: "6", "6.30", "07:30 bangun".
    static func clockTime(_ q: String) -> (hour: Int, minute: Int, label: String)? {
        guard let re = try? NSRegularExpression(pattern: "^(\\d{1,2})(?:[.:](\\d{2}))?(?![\\d])\\s*(.*)$"),
              let m = re.firstMatch(in: q, range: NSRange(q.startIndex..., in: q)),
              let hr = Range(m.range(at: 1), in: q), let h = Int(q[hr]), h < 24 else { return nil }
        var minute = 0
        if let mr = Range(m.range(at: 2), in: q) { minute = Int(q[mr]) ?? 0 }
        guard minute < 60 else { return nil }
        let label = Range(m.range(at: 3), in: q).map { String(q[$0]).trimmingCharacters(in: .whitespaces) } ?? ""
        return (h, minute, label)
    }

    static func clock(_ s: Double) -> String {
        let t = max(0, Int(s.rounded(.up)))
        return t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, (t % 3600) / 60, t % 60) : String(format: "%02d:%02d", t / 60, t % 60)
    }

    static func tilde(_ url: URL) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return url.path.hasPrefix(home) ? "~" + url.path.dropFirst(home.count) : url.path
    }
}

// Spotify playlists, albums and artists saved by pasting their link into the search.
final class Favorites {
    struct Item: Codable { var name: String; let uri: String }
    private(set) var items: [Item] = []
    private let key = "spotifyFavorites"

    init() {
        if let d = UserDefaults.standard.data(forKey: key), let list = try? JSONDecoder().decode([Item].self, from: d) { items = list }
    }

    /// open.spotify.com/playlist/ID?si=… or spotify:playlist:ID → spotify:playlist:ID
    static func uri(from text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard let re = try? NSRegularExpression(pattern: "(?:open\\.spotify\\.com/(?:intl-[a-z]+/)?|spotify:)(playlist|album|artist|track)[/:]([A-Za-z0-9]{10,})") else { return nil }
        guard let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
              let a = Range(m.range(at: 1), in: t), let b = Range(m.range(at: 2), in: t) else { return nil }
        return "spotify:\(t[a]):\(t[b])"
    }

    func add(_ uri: String) {
        guard !items.contains(where: { $0.uri == uri }) else { return }
        let parts = uri.split(separator: ":")
        items.append(Item(name: parts.count > 1 ? String(parts[1]) : "Spotify", uri: uri))
        save()
        // the real name from Spotify's public oEmbed endpoint
        guard parts.count == 3, let url = URL(string: "https://open.spotify.com/oembed?url=https://open.spotify.com/\(parts[1])/\(parts[2])") else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data, let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let title = j["title"] as? String else { return }
            DispatchQueue.main.async {
                guard let self, let i = self.items.firstIndex(where: { $0.uri == uri }) else { return }
                self.items[i].name = title
                self.save()
            }
        }.resume()
    }

    func remove(_ uri: String) { items.removeAll { $0.uri == uri }; save() }

    private func save() { UserDefaults.standard.set(try? JSONEncoder().encode(items), forKey: key) }
}
