import Foundation

private func state(_ json: String) -> ChessState { ChessState((try! JSONSerialization.jsonObject(with: Data(json.utf8))) as! [String: Any]) }

func chessTests() {
    // what the app sends, as it sends it
    let s = state(#"{"phase":"ready","live":true,"permission":true,"side":"white","over":"","best":{"piece":"knight","from":"g1","to":"f3","takes":null,"castle":null,"promotes":null,"check":false,"mate":false},"score":"+0.30","share":0.53,"reason":"only good move","hint":null,"arrows":true,"arrowsWork":true,"hints":false,"options":{"multipv":2,"threats":true,"evaluation":false,"reasons":true,"marks":true,"line_at_once":true,"line_moves":6},"can":{"switchTurn":true,"hint":true,"moves":true,"report":true},"theme":"kayu","themes":["kayu","hijau"],"pid":4711}"#)
    equal(s.phase, .ready, "phase"); check(s.live && s.permission && s.arrows && !s.hints, "switches")
    equal([s.good, s.moves], [2, 6], "numbers"); check(!s.evaluation && s.atOnce && s.threats, "options")
    equal(s.themes, ["kayu", "hijau"], "themes"); check(s.canHint && s.canSwitch && s.canStep && s.canReport, "can")
    let card = ChessText.card(.on, s)
    equal([card.big, card.title, card.sub], ["+0,3", "Kuda ke f3", "satu-satunya langkah bagus · giliran putih"], "the card")
    equal(card.button, .turn, "its button")
    equal(ChessState(["phase": "new one", "themes": 3, "options": "x"]).phase, .off, "what it doesn't know is left alone")

    // moves
    typealias M = ChessState.Move
    for (m, words) in [
        (M(piece: "pawn", to: "e4"), "Pion ke e4"),
        (M(piece: "knight", to: "e5", takes: "pawn"), "Kuda makan pion di e5"),
        (M(piece: "king", to: "g1", castle: "short"), "Rokade pendek"),
        (M(piece: "king", to: "c1", castle: "long", check: true), "Rokade panjang, skak"),
        (M(piece: "pawn", to: "h8", takes: "rook", promotes: "queen", check: true, mate: true), "Pion makan benteng di h8, jadi menteri, skak mat"),
        (M(piece: "bishop", to: "b5", check: true), "Gajah ke b5, skak"),
    ] { equal(ChessText.move(m), words, "move") }

    // scores
    for (from, to) in ["+0.30": "+0,3", "-1.25": "−1,3", "+0.04": "0,0", "-0.04": "0,0", "+12.00": "+12,0", "#3": "M3", "#-2": "−M2"] { equal(ChessText.score(from), to, "score") }

    // every reason that reasons.py can give
    for (from, to) in [
        "": "", "checkmate": "skak mat", "mate in 3": "mat dalam 3", "only legal move": "satu-satunya langkah", "takes back": "makan balik",
        "forks both rooks": "garpu dua benteng", "forks king and queen": "garpu raja dan menteri", "forks king, 2 rooks and knight": "garpu raja, 2 benteng dan kuda",
        "promotes a pawn": "pion jadi perwira", "wins a queen": "menang menteri", "wins 2 pawns": "menang 2 pion", "wins the exchange": "menang kualitas",
        "wins a queen for a rook": "menukar benteng dengan menteri", "wins material": "menang materi", "stops mate in 2": "mencegah mat dalam 2",
        "saves the knight": "menyelamatkan kuda", "only good move": "satu-satunya langkah bagus",
    ] { equal(ChessText.reason(from), to, "reason") }

    // the card, for everything that can be the matter
    func title(_ p: RemoteApp.Phase, _ change: (inout ChessState) -> Void = { _ in }) -> (String, RemoteCard.Button) {
        var t = s; change(&t); let c = ChessText.card(p, t); return (c.title, c.button)
    }
    func same(_ a: (String, RemoteCard.Button), _ b: (String, RemoteCard.Button), line: Int = #line) { check(a == b, "card: got \(a), wanted \(b)", line: line) }
    same(title(.off), ("Catur belum menyala", .start)); same(title(.starting), ("Menyalakan catur…", .none)); same(title(.stopping), ("Mematikan catur…", .none))
    same(title(.failed(.silent)), ("Catur tidak menjawab", .restart)); same(title(.failed(.elsewhere)), ("Catur sudah menyala di luar Guardia", .retry))
    same(title(.failed(.late)), ("Catur terlalu lama menyala", .restart)); same(title(.failed(.ended)), ("Catur berhenti sendiri", .retry)); same(title(.failed(.gone)), ("Catur tidak ditemukan", .retry))
    same(title(.on) { $0.permission = false; $0.themes = []; $0.phase = .off }, ("Belum boleh melihat layar", .permission))
    same(title(.on) { $0.themes = []; $0.phase = .off }, ("Belum ada tema papan", .addTheme))
    same(title(.on) { $0.phase = .engine }, ("Stockfish bermasalah", .window)); same(title(.on) { $0.phase = .stuck }, ("Rekaman layar macet", .restart))
    same(title(.on) { $0.phase = .off }, ("Siap membaca papan", .live)); same(title(.on) { $0.phase = .looking }, ("Mencari papan di layar", .none))
    same(title(.on) { $0.phase = .reading }, ("Membaca posisinya…", .none)); same(title(.on) { $0.phase = .unreadable }, ("Posisi tidak terbaca", .window))
    same(title(.on) { $0.over = "checkmate"; $0.best = nil }, ("Skak mat", .none)); same(title(.on) { $0.over = "over"; $0.best = nil }, ("Permainan selesai", .none))
    var mated = s; mated.best = M(piece: "queen", to: "f7", mate: true); mated.reason = "checkmate"
    equal(ChessText.card(.on, mated).sub, "giliran putih", "mate is said once")
    check(ChessText.card(.starting, .init()).sub.contains("Bukan untuk main rated"), "said while it starts, now that nobody presses a button first")

    equal(RemoteCard.Button.live.label, "Mulai", "as with a recording: it waits for a press")
    var off = s; off.phase = .off; equal(ChessText.status(off).0, "Siap", "it is not paused, it has not begun")
    // it switches itself off when there is no board for long
    var looking = s; looking.phase = .looking
    var paused = s; paused.phase = .off
    check(looking.isIdle && paused.isIdle, "no board, or not reading")
    for p in [ChessState.Phase.reading, .unreadable, .ready, .stuck, .engine] { var t = s; t.phase = p; check(!t.isIdle, "\(p) is not idle") }
    var bare = looking; bare.themes = []; check(!bare.isIdle, "a theme is being made")
    bare = looking; bare.permission = false; check(!bare.isIdle, "the permission is being given")
    let c = Chess("catur"); var ends = 0, window = false
    c.patience = 0.15; c.quit = { ends += 1 }; c.isInUse = { window }
    func pass(_ t: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: t)) }
    c.now = .init(phase: .on, state: looking); pass(0.08)
    c.now.state = s; pass(0.2); equal(ends, 0, "a board came in time")
    c.now.state = looking; c.hold = true; pass(0.25); equal(ends, 0, "not while the island is open: it reads nothing then")
    window = true; c.hold = false; pass(0.25); equal(ends, 0, "not while its window is open")
    window = false; pass(0.25); equal(ends, 1, "then it is")
    c.now = .init(phase: .off, state: .init()); pass(0.25); equal(ends, 1, "what is off stays alone")
    let t = Transcript("transkrip"); var tEnds = 0
    t.patience = 0.05; t.quit = { tEnds += 1 }; t.now = .init(phase: .on, state: .init()); pass(0.15); equal(tEnds, 0, "the transcript is never idle")
    // the folded island
    equal(ChessText.score(s), "+0,3", "the score"); check(ChessText.status(s).1 == .green, "green while all is well")
    var lost = s; lost.phase = .looking
    check(ChessText.score(lost) == nil && ChessText.status(lost).1 == .soft, "no old score while it looks for the board")
    same(title(.on) { $0.best = nil; $0.score = nil }, ("Menghitung", .turn))
    same(title(.on) { $0.best = nil; $0.hint = .init() }, ("Cari langkahnya dulu", .turn))
    same(title(.on) { $0.best = nil; $0.hint = .init(step: 1, piece: "knight", square: "g1") }, ("Gerakkan kuda di g1", .turn))
}
