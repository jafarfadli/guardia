import Foundation

private func state(_ change: (inout [String: Any]) -> Void = { _ in }) -> TranscriptState {
    var m = (try! JSONSerialization.jsonObject(with: Data(#"{"recording":true,"seconds":724.2,"online":true,"helps":true,"missing":[],"waiting":0,"microphone":true,"captions":false,"app":"com.hnc.Discord","appName":"Discord","language":"korean","translate":"indonesian","translateAll":true,"last":true,"pid":4711,"said":"Halo\nsemuanya","sources":[{"id":"com.hnc.Discord","name":"Discord","playing":true,"running":true},{"id":"x"}]}"#.utf8))) as! [String: Any]
    change(&m)
    return TranscriptState(m)
}
private func idle(_ change: (inout [String: Any]) -> Void = { _ in }) -> TranscriptState { state { $0["recording"] = false; $0["seconds"] = nil; $0["said"] = nil; change(&$0) } }

func transcriptTests() {
    // what the app sends, as it sends it
    let s = state()
    check(abs((s.seconds() ?? 0) - 724.2) < 0.5, "the clock of the recording"); equal(idle().seconds(), nil, "none")
    check(s.microphone && !s.captions && s.translateAll && s.last && s.online == true, "switches")
    equal([s.language, s.translate, s.appName], ["korean", "indonesian", "Discord"], "choices")
    equal(s.sources, [.init(id: "com.hnc.Discord", name: "Discord", playing: true, running: true)], "sources; what is no source is left out")
    equal(TranscriptState([:]).online, nil, "not known yet")
    var later = state { $0["seconds"] = 725.0 }; later.follow(s)
    equal(later.since, s.since, "a message that took a moment doesn't move the clock")
    var other = state { $0["seconds"] = 3.0 }; other.follow(s)
    check(other.seconds()! < 5, "another recording does")

    // a language that is picked is what everything gets translated into, English too
    func orders(_ to: String, _ s: TranscriptState) -> [String] { TranscriptText.translate(to: to, s).map { "\($0.what)=\($0.value)" } }
    equal(orders("indonesian", idle { $0["translateAll"] = false }), ["translateAll=true", "translate=indonesian"], "picked again, it also takes English")
    equal(orders("english", idle { $0["translate"] = "off"; $0["translateAll"] = false }), ["translateAll=true", "translate=english"], "from off")
    equal(orders("english", idle()), ["translate=english"], "nothing more to turn on")
    equal(orders("off", idle { $0["translateAll"] = false }), ["translate=off"], "off is only off")
    equal(TranscriptText.translation(idle()), "Indonesia", "everything into it")
    equal(TranscriptText.translation(idle { $0["translateAll"] = false }), "Indonesia, sebagian", "English stays as it is, and the row says so")
    equal(TranscriptText.translation(idle { $0["translate"] = "off"; $0["translateAll"] = false }), "Mati", "off")

    // below the clock
    equal(TranscriptText.below(s), "“Halo semuanya”", "what is said")
    equal(TranscriptText.below(state { $0["said"] = "kita pindah ke hari Kamis ya" }) { $0.count <= 18 }, "“…hari Kamis ya”", "the newest words, whole ones")
    equal(TranscriptText.tail("Donaudampfschifffahrt", fits: { _ in false }), "“Donaudampfschifffahrt”", "one long word stays")
    equal(TranscriptText.below(state { $0["said"] = nil }), "Mendengarkan Discord dan mikrofon", "nothing yet")
    equal(TranscriptText.below(state { $0["said"] = nil; $0["app"] = nil; $0["appName"] = nil; $0["microphone"] = false }), "Mendengarkan semua suara", "everything")
    for (change, words, lacks) in [
        ({ $0["trouble"] = "sound" }, "Hanya mikrofonmu yang terekam", true), ({ $0["missing"] = ["others"] }, "Hanya mikrofonmu yang terekam", true),
        ({ $0["missing"] = ["me"] }, "Mikrofon tidak ditemukan", true), ({ $0["trouble"] = "microphone" }, "Mikrofonmu belum diizinkan", true),
        ({ $0["online"] = false }, "Mac mini tidak terjangkau, teksnya dibuat Mac ini", false), ({ $0["online"] = false; $0["helps"] = false }, "Mac mini tidak terjangkau, teksnya menyusul", true),
    ] as [((inout [String: Any]) -> Void, String, Bool)] {
        equal(TranscriptText.below(state(change)), words, "below"); equal(state(change).lacks, lacks, "orange or red: \(words)")
    }

    // the card without a recording
    func same(_ p: RemoteApp.Phase, _ s: TranscriptState, _ title: String, _ sub: String, _ b: RemoteCard.Button, line: Int = #line) {
        let c = TranscriptText.card(p, s)
        check(c.title == title && c.sub == sub && c.button == b, "card: got \(c)", line: line)
    }
    same(.on, idle(), "Siap merekam", "Mendengarkan Discord dan mikrofon", .none)
    same(.on, idle { $0["work"] = ["kind": "text", "progress": 0.45] }, "Siap merekam", "Merapikan teks terakhir, 45%", .none)
    same(.on, idle { $0["work"] = ["kind": "summary", "progress": 0.0] }, "Siap merekam", "Menulis ringkasan, 0%", .none)
    same(.on, idle { $0["work"] = ["kind": "translation", "progress": 1.0] }, "Siap merekam", "Menerjemahkan, 100%", .none)
    same(.on, idle { $0["waiting"] = 2; $0["online"] = false; $0["trouble"] = "away" }, "Siap merekam", "2 rekaman menunggu Mac mini", .none)
    same(.on, idle { $0["online"] = false; $0["trouble"] = "away" }, "Siap merekam", "Tanpa Mac mini, teksnya dibuat Mac ini", .none)
    same(.on, idle { $0["trouble"] = "sound" }, "Suara Mac belum diizinkan", "macOS perlu izinmu sekali", .allow)
    same(.on, idle { $0["trouble"] = "microphone" }, "Mikrofon belum diizinkan", "Izinkan, atau matikan mikrofonnya di bawah", .allow)
    same(.on, idle { $0["trouble"] = "key"; $0["online"] = false }, "Mac mini menolak kuncinya", "Betulkan di setelan app transkrip", .settings)
    same(.off, .init(), "Transkrip belum menyala", "Merekam suara Mac dan mikrofon, lalu menuliskannya", .start)
    same(.failed(.ended), .init(), "Transkrip tidak bisa dibuka", "Pasang lagi appnya dengan ./install.sh", .retry)
    same(.failed(.silent), .init(), "Transkrip tidak menjawab", "Mungkin sedang macet", .restart)
    for (change, words, tint) in [({ _ in }, "Mac mini tersambung", .green), ({ $0["online"] = false }, "Mac mini tidak terjangkau", .orange), ({ $0["online"] = nil }, "Mencari Mac mini", .soft), ({ $0["trouble"] = "key" }, "Kunci ditolak", .red)] as [((inout [String: Any]) -> Void, String, Tint)] {
        let got = TranscriptText.status(idle(change)); check(got == (words, tint), "status \(got)")
    }
}
