import Foundation

// The chess app, what it tells, and what the island says about it. It sends data, not sentences; the
// one exception is why a move is best, in English and in a handful of forms, which is translated here.
final class Chess {
    struct Now: Equatable {
        var phase = RemoteApp.Phase.missing, state = ChessState()
        /// Installed here: without that the island doesn't mention chess at all.
        var known: Bool { phase != .missing }
        /// There is something to switch off.
        var runs: Bool { phase == .on || phase == .failed(.silent) || phase == .failed(.late) }
        /// Everything it needs is there, so its settings make sense.
        var works: Bool { phase == .on && state.permission && !state.themes.isEmpty && state.phase != .engine }
    }
    let app = RemoteApp(name: "catur")
    var now = Now() { didSet { if now != oldValue { onChange?(oldValue) } } }
    /// Called with what it was before.
    var onChange: ((Now) -> Void)?
    /// While the island is open it may cover the board, so that isn't read.
    var hold = false { didSet { if hold != oldValue { app.send("hold", hold) } } }

    init() {
        app.onMessage = { [unowned self] m in now.state = ChessState(m) }
        app.onChange = { [unowned self] in
            now = Now(phase: app.phase, state: app.phase == .on ? now.state : ChessState())
            if app.phase == .on, hold { app.send("hold", true) }
        }
    }
}

struct ChessState: Equatable {
    enum Phase: String { case off, looking, reading, unreadable, ready, permission, stuck, engine }
    struct Move: Equatable { var piece = "pawn", to = "", takes: String?, castle: String?, promotes: String?, check = false, mate = false }
    struct Hint: Equatable { var step = 0, piece: String?, square: String? }

    var phase = Phase.off, live = false, permission = true
    var side: String?, over = "", best: Move?, score: String?, reason = "", hint: Hint?
    var arrows = true, arrowsWork = true, hints = false
    var good = 3, threats = true, evaluation = true, reasons = true, marks = true, atOnce = false, moves = 4
    var canSwitch = false, canHint = false, canStep = false, canReport = false
    var theme = "", themes: [String] = []

    init() {}
    init(_ m: [String: Any]) {
        func b(_ d: [String: Any]?, _ k: String, _ other: Bool) -> Bool { d?[k] as? Bool ?? other }
        phase = (m["phase"] as? String).flatMap(Phase.init) ?? .off
        live = b(m, "live", false); permission = b(m, "permission", true)
        side = m["side"] as? String; over = m["over"] as? String ?? ""
        score = m["score"] as? String; reason = m["reason"] as? String ?? ""
        if let x = m["best"] as? [String: Any], let to = x["to"] as? String {
            best = Move(piece: x["piece"] as? String ?? "pawn", to: to, takes: x["takes"] as? String, castle: x["castle"] as? String, promotes: x["promotes"] as? String, check: b(x, "check", false), mate: b(x, "mate", false))
        }
        if let x = m["hint"] as? [String: Any] { hint = Hint(step: x["step"] as? Int ?? 0, piece: x["piece"] as? String, square: x["square"] as? String) }
        arrows = b(m, "arrows", true); arrowsWork = b(m, "arrowsWork", true); hints = b(m, "hints", false)
        let o = m["options"] as? [String: Any], c = m["can"] as? [String: Any]
        good = o?["multipv"] as? Int ?? 3; moves = o?["line_moves"] as? Int ?? 4
        threats = b(o, "threats", true); evaluation = b(o, "evaluation", true); reasons = b(o, "reasons", true); marks = b(o, "marks", true); atOnce = b(o, "line_at_once", false)
        canSwitch = b(c, "switchTurn", false); canHint = b(c, "hint", false); canStep = b(c, "moves", false); canReport = b(c, "report", false)
        theme = m["theme"] as? String ?? ""; themes = m["themes"] as? [String] ?? []
    }
}

enum ChessText {
    private static let pieces = ["king": "raja", "queen": "menteri", "rook": "benteng", "bishop": "gajah", "knight": "kuda", "pawn": "pion"]
    private static func p(_ s: String) -> String { pieces[s] ?? (s.hasSuffix("s") ? pieces[String(s.dropLast())] : nil) ?? s }

    static func move(_ m: ChessState.Move) -> String {
        var s: String
        if let c = m.castle { s = c == "long" ? "Rokade panjang" : "Rokade pendek" } else {
            s = p(m.piece).capitalizedFirst + (m.takes.map { " makan \(p($0)) di \(m.to)" } ?? " ke \(m.to)")
        }
        if let q = m.promotes { s += ", jadi \(p(q))" }
        return s + (m.mate ? ", skak mat" : m.check ? ", skak" : "")
    }

    /// "+0.30" as "+0,3", from white's side; a forced mate as "M3".
    static func score(_ s: String) -> String {
        if s.hasPrefix("#") { return s.replacingOccurrences(of: "#-", with: "−M").replacingOccurrences(of: "#", with: "M") }
        guard let v = Double(s) else { return s }
        let r = (v * 10).rounded() / 10
        return r == 0 ? "0,0" : (r > 0 ? "+" : "−") + String(format: "%.1f", abs(r)).replacingOccurrences(of: ".", with: ",")
    }

    static func reason(_ s: String) -> String {
        let fixed = ["checkmate": "skak mat", "only legal move": "satu-satunya langkah", "only good move": "satu-satunya langkah bagus", "takes back": "makan balik",
                     "promotes a pawn": "pion jadi perwira", "wins the exchange": "menang kualitas", "wins material": "menang materi"]
        if let f = fixed[s] { return f }
        let w = s.split(separator: " ").map(String.init)
        func list(_ words: [String]) -> String {
            if words.first == "both", words.count == 2 { return "dua \(p(words[1]))" }
            return words.map { t in t == "and" ? "dan" : t.hasSuffix(",") ? p(String(t.dropLast())) + "," : p(t) }.joined(separator: " ")
        }
        switch (w.first, w.count) {
        case ("mate", 3): return "mat dalam \(w[2])"
        case ("stops", 4) where w[1] == "mate": return "mencegah mat dalam \(w[3])"
        case ("forks", 2...): return "garpu " + list(Array(w[1...]))
        case ("saves", 3): return "menyelamatkan \(p(w[2]))"
        case ("wins", 3) where w[1] == "a": return "menang \(p(w[2]))"
        case ("wins", 3) where Int(w[1]) != nil: return "menang \(w[1]) \(p(w[2]))"
        case ("wins", 6) where w[3] == "for": return "menukar \(p(w[5])) dengan \(p(w[2]))"
        default: return s
        }
    }

    static func side(_ s: String?) -> String { s == "white" ? "giliran putih" : s == "black" ? "giliran hitam" : "" }

    /// The words beside the switch, and the colour of the dot before them.
    static func status(_ s: ChessState) -> (String, Tint) {
        if !s.permission { return ("Belum ada izin", .orange) }
        switch s.phase {
        case .off: return ("Dijeda", .soft)
        case .looking: return ("Mencari papan", .soft)
        case .reading: return ("Membaca papan", .soft)
        case .unreadable: return ("Tidak terbaca", .orange)
        case .ready: return ("Membaca papan", .green)
        case .permission: return ("Belum ada izin", .orange)
        case .stuck: return ("Macet", .red)
        case .engine: return ("Stockfish bermasalah", .red)
        }
    }

    /// The folded island: the board in the colour of how it goes, and the score.
    static func pill(_ s: ChessState) -> (tint: Tint, word: String?) {
        let tint = status(s).1
        return (tint == .green ? .text : tint, s.phase == .ready ? s.score.map(score) : nil)
    }

    /// The card: what matters most now, in one line and a half, and the button that helps.
    struct Card: Equatable {
        enum Button: Equatable { case start, retry, restart, permission, turn, window, addTheme, live, none
            var label: String {
                switch self {
                case .start: return "Nyalakan"
                case .retry: return "Coba lagi"
                case .restart: return "Mulai ulang"
                case .permission: return "Buka Setelan"
                case .turn: return "Ganti giliran"
                case .window: return "Buka jendela"
                case .addTheme: return "Tambah tema"
                case .live: return "Baca papan"
                case .none: return ""
                }
            }
        }
        var big = "", title = "", sub = "", button = Button.none, busy = false
    }

    static func card(_ phase: RemoteApp.Phase, _ s: ChessState) -> Card {
        switch phase {
        case .missing, .off: return Card(title: "Catur belum menyala", sub: "Untuk analisis, puzzle, dan review. Bukan untuk main rated.", button: .start)
        case .starting: return Card(title: "Menyalakan catur…", sub: "Beberapa detik", busy: true)
        case .stopping: return Card(title: "Mematikan catur…", busy: true)
        case .failed(.silent): return Card(title: "Catur tidak menjawab", sub: "Mungkin sedang macet", button: .restart)
        case .failed(.elsewhere): return Card(title: "Catur sudah menyala di luar Guardia", sub: "Matikan dulu dari ikon kuda di menu bar", button: .retry)
        case .failed(.late): return Card(title: "Catur terlalu lama menyala", sub: "Catatannya di ~/Library/Logs/Guardia", button: .restart)
        case .failed(.ended): return Card(title: "Catur berhenti sendiri", sub: "Catatannya di ~/Library/Logs/Guardia", button: .retry)
        case .failed(.gone): return Card(title: "Catur tidak ditemukan", sub: "Foldernya sepertinya pindah. Nyalakan sekali dari Terminal", button: .retry)
        case .on: break
        }
        if !s.permission { return Card(title: "Belum boleh melihat layar", sub: "Izinkan Guardia merekam layar, lalu mulai ulang", button: .permission) }
        if s.phase == .engine { return Card(title: "Stockfish bermasalah", sub: "Keterangannya ada di jendela", button: .window) }
        if s.phase == .stuck { return Card(title: "Rekaman layar macet", sub: "Tutup app lain yang merekam layar, lalu mulai ulang", button: .restart) }
        if s.themes.isEmpty { return Card(title: "Belum ada tema papan", sub: "Buka posisi awal di situs caturmu, lalu tambahkan", button: .addTheme) }
        switch s.phase {
        case .off: return Card(title: "Tidak membaca papan", sub: "Nyalakan lagi kapan saja, juga dengan ⌃⌥Z", button: .live)
        case .looking, .permission: return Card(title: "Mencari papan di layar", sub: "Buka papan 2D di layar ini", busy: true)
        case .reading: return Card(title: "Membaca posisinya…", busy: true)
        case .unreadable: return Card(title: "Posisi tidak terbaca", sub: "Betulkan petaknya di jendela", button: .window)
        default: break
        }
        let turn = side(s.side)
        if s.over == "checkmate" { return Card(title: "Skak mat", sub: "Permainan selesai") }
        if !s.over.isEmpty { return Card(title: "Permainan selesai", sub: turn) }
        if let h = s.hint {
            if h.step > 0, let q = h.piece, let at = h.square { return Card(big: "?", title: "Gerakkan \(p(q)) di \(at)", sub: "Petunjuk lagi untuk langkahnya · \(turn)", button: .turn) }
            return Card(big: "?", title: "Cari langkahnya dulu", sub: "Petunjuk pertama: bidaknya · \(turn)", button: .turn)
        }
        guard let b = s.best else { return Card(big: "…", title: "Menghitung", sub: turn, button: .turn) }
        return Card(big: s.score.map(score) ?? "", title: move(b), sub: [b.mate ? "" : reason(s.reason), turn].filter { !$0.isEmpty }.joined(separator: " · "), button: .turn)
    }
}
