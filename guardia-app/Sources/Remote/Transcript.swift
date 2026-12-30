import Foundation

// The transcript app: what it tells, and what the island says about it. It is started with `open`, so
// that the microphone and the sound of the Mac stay allowed to it and not to Guardia.
typealias Transcript = Remote<TranscriptState>

struct TranscriptState: RemoteState {
    enum Trouble: String { case sound, microphone, key, away }
    struct Work: Equatable { var kind = "", progress = 0.0 }
    struct Source: Equatable { var id = "", name = "", playing = false, running = true }

    /// When the recording began, by its own clock; nil: there is none.
    var since: Date?
    var trouble: Trouble?, online: Bool?, helps = false, missing: Set<String> = []
    var work: Work?, waiting = 0
    var microphone = true, captions = true
    var app: String?, appName: String?, sources: [Source] = []
    var language = "automatic", translate = "off", translateAll = false
    var said = "", last = false

    init() {}
    init(_ m: [String: Any]) {
        if m["recording"] as? Bool == true { since = Date(timeIntervalSinceNow: -(m["seconds"] as? Double ?? 0)) }
        trouble = (m["trouble"] as? String).flatMap(Trouble.init); online = m["online"] as? Bool; helps = m["helps"] as? Bool ?? false
        missing = Set(m["missing"] as? [String] ?? [])
        if let w = m["work"] as? [String: Any], let k = w["kind"] as? String { work = Work(kind: k, progress: w["progress"] as? Double ?? 0) }
        waiting = m["waiting"] as? Int ?? 0
        microphone = m["microphone"] as? Bool ?? true; captions = m["captions"] as? Bool ?? true
        app = m["app"] as? String; appName = m["appName"] as? String
        sources = (m["sources"] as? [[String: Any]] ?? []).compactMap { s in
            guard let id = s["id"] as? String, let name = s["name"] as? String else { return nil }
            return Source(id: id, name: name, playing: s["playing"] as? Bool ?? false, running: s["running"] as? Bool ?? true)
        }
        language = m["language"] as? String ?? "automatic"; translate = m["translate"] as? String ?? "off"; translateAll = m["translateAll"] as? Bool ?? false
        said = m["said"] as? String ?? ""; last = m["last"] as? Bool ?? false
    }

    mutating func follow(_ old: TranscriptState) {
        // the messages take a moment, now more and now less: the clock shouldn't jump for that
        if let a = since, let b = old.since, abs(a.timeIntervalSince(b)) < 1 { since = b }
    }

    /// The time of the recording, or nil.
    func seconds(at now: Date = Date()) -> Double? { since.map { max(0, now.timeIntervalSince($0)) } }
    /// It records, but not everything that is wanted.
    var lacks: Bool { trouble == .sound || trouble == .microphone || !missing.isEmpty || online == false && !helps }
}

enum TranscriptText {
    static let languages = ["automatic": "Otomatis", "indonesian": "Hanya Indonesia", "english": "Hanya Inggris", "korean": "Hanya Korea"]
    static let translations = ["english": "Inggris", "indonesian": "Indonesia", "off": "Mati"]

    /// What to tell the app when a language is picked. By itself it leaves out English and Indonesian, as
    /// languages one knows, so an English video stayed without a translation: picking one takes them along.
    static func translate(to: String, _ s: TranscriptState) -> [(what: String, value: Any)] {
        (to == "off" || s.translateAll ? [] : [("translateAll", true)]) + [("translate", to)]
    }
    /// The value in the row; "sebagian": English and Indonesian stay as they are.
    static func translation(_ s: TranscriptState) -> String {
        (translations[s.translate] ?? s.translate) + (s.translate == "off" || s.translateAll ? "" : ", sebagian")
    }

    static func source(_ s: TranscriptState) -> String { s.appName ?? s.app ?? "Semua suara" }

    /// The words at the top right, and the colour of the dot before them.
    static func status(_ s: TranscriptState) -> (String, Tint) {
        if s.trouble == .key { return ("Kunci ditolak", .red) }
        switch s.online {
        case true?: return ("Mac mini tersambung", .green)
        case false?: return ("Mac mini tidak terjangkau", .orange)
        case nil: return ("Mencari Mac mini", .soft)
        }
    }

    /// What it listens to: "Discord dan mikrofon".
    private static func hears(_ s: TranscriptState) -> String {
        "Mendengarkan " + (s.appName ?? s.app ?? "semua suara") + (s.microphone ? " dan mikrofon" : "")
    }

    /// The newest words that fit, whole ones.
    static func tail(_ said: String, fits: (String) -> Bool) -> String {
        if fits("“\(said)”") { return "“\(said)”" }
        var words = said.split(separator: " ").map(String.init)
        while words.count > 1 {
            words.removeFirst()
            let s = "“…\(words.joined(separator: " "))”"
            if fits(s) { return s }
        }
        return "“\(said)”"
    }

    /// Below the time of a recording.
    static func below(_ s: TranscriptState, fits: (String) -> Bool = { _ in true }) -> String {
        if s.trouble == .sound || s.missing.contains("others") { return "Hanya mikrofonmu yang terekam" }
        if s.trouble == .microphone { return "Mikrofonmu belum diizinkan" }
        if s.missing.contains("me") { return "Mikrofon tidak ditemukan" }
        if s.online == false { return s.helps ? "Mac mini tidak terjangkau, teksnya dibuat Mac ini" : "Mac mini tidak terjangkau, teksnya menyusul" }
        let said = s.said.split(whereSeparator: \.isNewline).joined(separator: " ")
        return said.isEmpty ? hears(s) : tail(said.hasPrefix("…") ? String(said.dropFirst()) : said, fits: fits)
    }

    static func card(_ phase: RemoteApp.Phase, _ s: TranscriptState) -> RemoteCard {
        if let c = RemoteCard.waiting(phase, "Transkrip", off: "Merekam suara Mac dan mikrofon, lalu menuliskannya", outside: "Matikan dulu dari ikonnya di menu bar", gone: "Pasang lagi appnya dengan ./install.sh") {
            // `open` that ends badly has not found the app
            return phase == .failed(.ended) ? RemoteCard(title: "Transkrip tidak bisa dibuka", sub: "Pasang lagi appnya dengan ./install.sh", button: .retry) : c
        }
        switch s.trouble {
        case .sound: return RemoteCard(title: "Suara Mac belum diizinkan", sub: "macOS perlu izinmu sekali", button: .allow)
        case .microphone: return RemoteCard(title: "Mikrofon belum diizinkan", sub: "Izinkan, atau matikan mikrofonnya di bawah", button: .allow)
        case .key: return RemoteCard(title: "Mac mini menolak kuncinya", sub: "Betulkan di setelan app transkrip", button: .settings)
        case .away, nil: break
        }
        var sub = hears(s)
        if let w = s.work {
            let part = "\(Int((w.progress * 100).rounded()))%"
            sub = (["summary": "Menulis ringkasan", "translation": "Menerjemahkan"][w.kind] ?? "Merapikan teks terakhir") + ", \(part)"
        } else if s.waiting > 0 { sub = "\(s.waiting) rekaman menunggu Mac mini" }
        else if s.online == false { sub = s.helps ? "Tanpa Mac mini, teksnya dibuat Mac ini" : "Tanpa Mac mini, teksnya menyusul" }
        return RemoteCard(title: "Siap merekam", sub: sub)
    }
}
