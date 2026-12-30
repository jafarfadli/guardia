import Foundation

// The chess app: what it tells, and what the island says about it. It sends data, not sentences; the
// one exception is why a move is best, in English and in a handful of forms, which is translated here.
typealias Chess = Remote<ChessState>

extension Remote.Now where State == ChessState {
    /// Everything it needs is there, so its settings make sense.
    var works: Bool { phase == .on && state.permission && !state.themes.isEmpty && state.phase != .engine }
}

struct ChessState: RemoteState {
    enum Phase: String { case off, looking, reading, unreadable, ready, permission, stuck, engine }
    struct Move: Equatable { var piece = "pawn", to = "", takes: String?, castle: String?, promotes: String?, check = false, mate = false }
    struct Hint: Equatable { var step = 0, piece: String?, square: String? }

    var phase = Phase.off, live = false, permission = true
    var side: String?, over = "", best: Move?, score: String?, reason = "", hint: Hint?
    var arrows = true, arrowsWork = true, hints = false
    var good = 3, threats = true, evaluation = true, reasons = true, marks = true, atOnce = false, moves = 4
    var canSwitch = false, canHint = false, canStep = false, canReport = false
    var theme = "", themes: [String] = []

    /// No board on the screen, or not reading. Without a theme or the permission somebody is busy with that.
    var isIdle: Bool { (phase == .looking || phase == .off) && permission && !themes.isEmpty }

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
        case .off: return ("Siap", .soft)
        case .looking: return ("Mencari papan", .soft)
        case .reading: return ("Membaca papan", .soft)
        case .unreadable: return ("Tidak terbaca", .orange)
        case .ready: return ("Membaca papan", .green)
        case .permission: return ("Belum ada izin", .orange)
        case .stuck: return ("Macet", .red)
        case .engine: return ("Stockfish bermasalah", .red)
        }
    }

    /// The folded island shows the score beside the board, whose colour says how it goes.
    static func score(_ s: ChessState) -> String? { s.phase == .ready ? s.score.map(score) : nil }

    /// The card: what matters most now, in one line and a half, and the button that helps.
    static func card(_ phase: RemoteApp.Phase, _ s: ChessState) -> RemoteCard {
        if phase == .starting { return RemoteCard(title: "Menyalakan catur…", sub: "Untuk analisis, puzzle, dan review. Bukan untuk main rated.", busy: true) }
        if let c = RemoteCard.waiting(phase, "Catur", off: "Untuk analisis, puzzle, dan review. Bukan untuk main rated.", outside: "Matikan dulu dari ikon kuda di menu bar", gone: "Foldernya sepertinya pindah. Nyalakan sekali dari Terminal") { return c }
        if !s.permission { return RemoteCard(title: "Belum boleh melihat layar", sub: "Izinkan Guardia merekam layar, lalu mulai ulang", button: .permission) }
        if s.phase == .engine { return RemoteCard(title: "Stockfish bermasalah", sub: "Keterangannya ada di jendela", button: .window) }
        if s.phase == .stuck { return RemoteCard(title: "Rekaman layar macet", sub: "Tutup app lain yang merekam layar, lalu mulai ulang", button: .restart) }
        if s.themes.isEmpty { return RemoteCard(title: "Belum ada tema papan", sub: "Buka posisi awal di situs caturmu, lalu tambahkan", button: .addTheme) }
        switch s.phase {
        case .off: return RemoteCard(title: "Siap membaca papan", sub: "Buka papannya, lalu mulai. Bisa juga dengan ⌃⌥Z", button: .live)
        case .looking, .permission: return RemoteCard(title: "Mencari papan di layar", sub: "Buka papan 2D di layar ini", busy: true)
        case .reading: return RemoteCard(title: "Membaca posisinya…", busy: true)
        case .unreadable: return RemoteCard(title: "Posisi tidak terbaca", sub: "Betulkan petaknya di jendela", button: .window)
        default: break
        }
        let turn = side(s.side)
        if s.over == "checkmate" { return RemoteCard(title: "Skak mat", sub: "Permainan selesai") }
        if !s.over.isEmpty { return RemoteCard(title: "Permainan selesai", sub: turn) }
        if let h = s.hint {
            if h.step > 0, let q = h.piece, let at = h.square { return RemoteCard(big: "?", title: "Gerakkan \(p(q)) di \(at)", sub: "Petunjuk lagi untuk langkahnya · \(turn)", button: .turn) }
            return RemoteCard(big: "?", title: "Cari langkahnya dulu", sub: "Petunjuk pertama: bidaknya · \(turn)", button: .turn)
        }
        guard let b = s.best else { return RemoteCard(big: "…", title: "Menghitung", sub: turn, button: .turn) }
        return RemoteCard(big: s.score.map(score) ?? "", title: move(b), sub: [b.mate ? "" : reason(s.reason), turn].filter { !$0.isEmpty }.joined(separator: " · "), button: .turn)
    }
}
