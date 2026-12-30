import SwiftUI

// Everything the island shows. The controller writes it, the views read it; a value is only
// written when it changed, so nothing is drawn again for nothing.
@Observable final class IslandState {
    enum Page: Equatable {
        case status, music, timer, toast, ring, drop, dragging, home, list, notes, chess, transcript, recording
        /// The big black sheet, with the keyboard.
        var open: Bool { [.home, .list, .notes, .chess, .transcript].contains(self) }
    }
    /// One piece of the folded island.
    enum Part: Equatable {
        case cover(CGImage?), symbol(String, Tint), dot(Tint), text(String, Tint, max: CGFloat)
        static func == (a: Part, b: Part) -> Bool {
            switch (a, b) {
            case let (.cover(x), .cover(y)): return x === y
            case let (.symbol(x, s), .symbol(y, t)): return x == y && s == t
            case let (.dot(x), .dot(y)): return x == y
            case let (.text(x, s, m), .text(y, t, n)): return x == y && s == t && m == n
            default: return false
            }
        }
        var width: CGFloat {
            switch self {
            case .cover: return 18
            case .symbol: return 16
            case .dot: return 9
            case let .text(s, _, m): return min(m, UI.width(s, 13))
            }
        }
    }
    struct Song: Equatable {
        var title: String, artist: String, playing: Bool, duration: Double, cover: CGImage?
        static func == (a: Song, b: Song) -> Bool { a.title == b.title && a.artist == b.artist && a.playing == b.playing && a.duration == b.duration && a.cover === b.cover }
    }
    struct Countdown: Equatable { var clock: String, name: String, part: Double, focus: Bool }
    struct Recording: Equatable { var clock: String, source: String, lacks: Bool }
    struct Ringing: Equatable { var title: String, subtitle: String, action: String? }
    struct Key: Equatable { var key: String, does: String }

    var page: Page = .status
    var size = CGSize(width: 70, height: 28)
    var gap: CGFloat = 4
    var radius: CGFloat = 14

    var pill: [Part] = []
    var song: Song?
    var position = 0.0
    var countdown: Countdown?
    var focusOn = false
    var toast: (symbol: String, tint: Tint, text: String) = ("", .soft, "")
    var ringing = Ringing(title: "", subtitle: "", action: nil)
    var dropping = 0
    var inShelf = 0

    // other apps that are driven from here
    var chess = Chess.Now()
    var transcript = Transcript.Now()
    var recording: Recording?

    // the open island
    var crumb: String?
    var placeholder = ""
    var empty = ""
    var typed = false
    var rows: [Command] = []
    var selected = -1
    /// Goes up when the keyboard moved the selection: only then does the list scroll to it.
    var stepped = 0
    var keys: [Key] = []
    var notice = ""
    var noteTags: Set<String> = []
    struct Note: Equatable, Identifiable { var id: String, name: String, colour: String }
    var noteList: [Note] = []
    var noteOpen: String?
    var notePaper = ""
    /// One was just thrown away and can still be put back.
    var noteGone = false

    // ------------------------------------------------------------------ sizes
    static let width: CGFloat = 640, header: CGFloat = 60, row: CGFloat = 50, footer: CGFloat = 42, visible = 7
    static let tile: CGFloat = 78, card: CGFloat = 58, label: CGFloat = 26
    static let folded: CGFloat = 28
    // the pages of other apps
    static let toolHeader: CGFloat = 58, toolCard: CGFloat = 74, toolRow: CGFloat = 54, toolButton: CGFloat = 44
    static let noteText = CGRect(x: NotesPage.side + 18, y: NotesPage.top + NotesPage.tools + 4, width: width - NotesPage.side - 30, height: 420 - footer - NotesPage.top - NotesPage.tools - 8)

    /// What is going on, the most important first; the home page has room for two.
    enum Card { case recording, countdown, song }
    var cards: [Card] { Array(([recording == nil ? nil : .recording, countdown == nil && !focusOn ? nil : .countdown, song == nil ? nil : .song] as [Card?]).compactMap { $0 }.prefix(2)) }
    func size(of page: Page, hover: Bool) -> CGSize {
        switch page {
        case .status:
            let w = pill.reduce(0) { $0 + $1.width } + CGFloat(max(0, pill.count - 1)) * 8 + 28
            return CGSize(width: w + (hover ? 8 : 0), height: IslandState.folded + (hover ? 2 : 0))
        case .music: return CGSize(width: 360, height: 140)
        case .timer: return CGSize(width: 320, height: 72)
        case .recording: return CGSize(width: 360, height: 72)
        case .toast: return CGSize(width: 340, height: 56)
        case .ring: return CGSize(width: 460, height: 76)
        case .drop: return CGSize(width: 330, height: 96)
        case .dragging: return CGSize(width: UI.width(IslandState.dragText, 13) + 54, height: 32)
        case .home:
            return CGSize(width: IslandState.width, height: IslandState.header + (!cards.isEmpty ? IslandState.label + IslandState.card + 8 : 0) + IslandState.tile * 2 + 8 + 14)
        case .list:
            return CGSize(width: IslandState.width, height: IslandState.header + CGFloat(min(IslandState.visible, max(1, rows.count))) * IslandState.row + 8 + IslandState.footer)
        case .notes: return CGSize(width: IslandState.width, height: 420)
        case .chess:
            let settings = chess.works ? 8 + IslandState.toolButton + 4 * (8 + IslandState.toolRow) : 0
            return CGSize(width: IslandState.width, height: IslandState.toolHeader + IslandState.toolCard + settings + 14 + (chess.runs ? IslandState.footer : 0))
        case .transcript:
            let settings = transcript.phase == .on ? 8 + IslandState.toolButton + 2 * (8 + IslandState.toolRow) : 0
            return CGSize(width: IslandState.width, height: IslandState.toolHeader + IslandState.toolCard + settings + 14 + (transcript.runs ? IslandState.footer : 0))
        }
    }
    static let dragText = "Lepaskan di app tujuan"
    func radius(of page: Page) -> CGFloat {
        switch page {
        case .status: return 15
        case .dragging: return 16
        case .toast, .drop: return 24
        default: return 28
        }
    }
    static func gap(of page: Page) -> CGFloat { page.open ? 8 : 4 }
    /// Room round the island for its shadow.
    static func pad(of page: Page) -> CGFloat { page.open ? 48 : 18 }
}
