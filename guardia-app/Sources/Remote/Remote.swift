import Foundation

// Another app as the island knows it: its line and the last it said.
protocol RemoteState: Equatable {
    init()
    init(_ message: [String: Any])
    /// Takes over from the state before it what would only seem to have changed.
    mutating func follow(_ old: Self)
}
extension RemoteState { mutating func follow(_ old: Self) {} }

final class Remote<State: RemoteState> {
    struct Now: Equatable {
        var phase = RemoteApp.Phase.missing, state = State()
        /// Installed here: without that the island doesn't mention it at all.
        var known: Bool { phase != .missing }
        /// There is something to switch off.
        var runs: Bool { phase == .on || phase == .failed(.silent) || phase == .failed(.late) }
    }
    let app: RemoteApp
    var now = Now() { didSet { if now != oldValue { onChange?(oldValue) } } }
    /// Called with what it was before.
    var onChange: ((Now) -> Void)?
    /// The island is open. Chess doesn't read a board that it may cover; the transcript tells what is
    /// said only then.
    var hold = false { didSet { if hold != oldValue { app.send("hold", hold) } } }

    init(_ name: String) {
        app = RemoteApp(name: name)
        app.onMessage = { [unowned self] m in var s = State(m); s.follow(now.state); now.state = s }
        app.onChange = { [unowned self] in
            now = Now(phase: app.phase, state: app.phase == .on ? now.state : State())
            if app.phase == .on, hold { app.send("hold", true) }
        }
    }
}

/// What such a page says at the top: one line and a half, and the one button that helps.
struct RemoteCard: Equatable {
    enum Button: Equatable {
        case start, retry, restart, permission, turn, window, addTheme, live, allow, settings, none
        var label: String {
            switch self {
            case .start: return "Nyalakan"
            case .retry: return "Coba lagi"
            case .restart: return "Mulai ulang"
            case .permission: return "Buka Setelan"
            case .settings: return "Buka setelan"
            case .turn: return "Ganti giliran"
            case .window: return "Buka jendela"
            case .addTheme: return "Tambah tema"
            case .live: return "Baca papan"
            case .allow: return "Izinkan"
            case .none: return ""
            }
        }
    }
    var big = "", title = "", sub = "", button = Button.none, busy = false

    /// While the app isn't there; nil when it is.
    static func waiting(_ phase: RemoteApp.Phase, _ app: String, off: String, outside: String, gone: String) -> RemoteCard? {
        let log = "Catatannya di ~/Library/Logs/Guardia"
        switch phase {
        case .on: return nil
        case .missing, .off: return RemoteCard(title: "\(app) belum menyala", sub: off, button: .start)
        case .starting: return RemoteCard(title: "Menyalakan \(app.lowercased())…", sub: "Beberapa detik", busy: true)
        case .stopping: return RemoteCard(title: "Mematikan \(app.lowercased())…", busy: true)
        case .failed(.silent): return RemoteCard(title: "\(app) tidak menjawab", sub: "Mungkin sedang macet", button: .restart)
        case .failed(.elsewhere): return RemoteCard(title: "\(app) sudah menyala di luar Guardia", sub: outside, button: .retry)
        case .failed(.late): return RemoteCard(title: "\(app) terlalu lama menyala", sub: log, button: .restart)
        case .failed(.ended): return RemoteCard(title: "\(app) berhenti sendiri", sub: log, button: .retry)
        case .failed(.gone): return RemoteCard(title: "\(app) tidak ditemukan", sub: gone, button: .retry)
        }
    }
}
