import SwiftUI

// The look of everything Guardia puts above windows: black, SF, SF Symbols (docs/DESIGN-UI.md).
// Colour only means something: red stops or records, green is on, orange counts down or warns,
// blue is the caret and the selection. The paper and ink of DESIGN.md stay on the wall.
enum UI {
    static let back = Color(red: 0.055, green: 0.055, blue: 0.06)
    static let edge = Color.white.opacity(0.16)
    static let line = Color.white.opacity(0.10)
    static let fill = Color.white.opacity(0.08)
    static let fillHover = Color.white.opacity(0.13)
    static let fillStrong = Color.white.opacity(0.16)
    static let text = Color.white.opacity(0.96)
    static let soft = Color.white.opacity(0.62)
    static let faint = Color.white.opacity(0.48)
    static let red = Color(red: 1, green: 0.27, blue: 0.23)
    static let green = Color(red: 0.19, green: 0.82, blue: 0.35)
    static let orange = Color(red: 1, green: 0.62, blue: 0.04)
    static let blue = Color(red: 0.04, green: 0.52, blue: 1)

    // the same for AppKit's text views
    static let nsText = NSColor.white.withAlphaComponent(0.96)
    static let nsSoft = NSColor.white.withAlphaComponent(0.62)
    static let nsBlue = NSColor(srgbRed: 0.04, green: 0.52, blue: 1, alpha: 1)

    static func width(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight = .semibold) -> CGFloat {
        ceil(NSAttributedString(string: s, attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)]).size().width)
    }

    /// Springs like the island on an iPhone; a short fade when motion is reduced.
    static var morph: Animation {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.36, dampingFraction: 0.84)
    }
    static let settled = 0.6      // seconds until the morph has come to rest
}

extension Tint {
    var color: Color {
        switch self {
        case .text: return UI.text
        case .soft: return UI.soft
        case .red: return UI.red
        case .green: return UI.green
        case .orange: return UI.orange
        }
    }
}

extension Command.Icon {
    var symbol: String {
        switch self {
        case .terminal: return "apple.terminal.fill"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .music: return "music.note"
        case .next: return "forward.fill"
        case .prev: return "backward.fill"
        case .folder: return "folder.fill"
        case .timer: return "timer"
        case .alarm: return "alarm.fill"
        case .focus: return "moon.fill"
        case .cat: return "cat.fill"
        case .search: return "magnifyingglass"
        case .star: return "star.fill"
        case .stop: return "stop.fill"
        case .home: return "house.fill"
        case .notes: return "note.text"
        case .tray: return "tray.full.fill"
        case .app: return "app.fill"
        case .lock: return "lock.fill"
        case .photo: return "photo.fill"
        case .chess: return "checkerboard.rectangle"
        case .transcript: return "captions.bubble.fill"
        case .record: return "record.circle"
        case .mark: return "bookmark.fill"
        }
    }
}

/// A round button: controls of music and timers, back.
struct RoundButton: View {
    let symbol: String, label: String
    var size: CGFloat = 34, glyph: CGFloat = 14
    var fill = UI.fillStrong
    let run: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: run) {
            Image(systemName: symbol).font(.system(size: glyph, weight: .semibold)).foregroundStyle(UI.text)
                .frame(width: size, height: size)
                .background(fill, in: Circle())
                .overlay(Circle().fill(.white.opacity(over ? 0.10 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(Pressed())
        .onHover { over = $0 }
        .help(label).accessibilityLabel(label)
    }
}

struct CapsuleButton: View {
    let title: String
    var fill = UI.fillStrong, ink = UI.text
    let run: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: run) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(ink).lineLimit(1).fixedSize()
                .padding(.horizontal, 14).frame(height: 32)
                .background(fill, in: Capsule())
                .overlay(Capsule().fill(.white.opacity(over ? 0.10 : 0)))
                .contentShape(Capsule())
        }
        .buttonStyle(Pressed())
        .onHover { over = $0 }
    }
}

struct Pressed: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.95 : 1).animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A key and what it does.
struct KeyHint: View {
    let key: String, does: String
    var body: some View {
        HStack(spacing: 5) {
            Text(key).font(.system(size: 12, weight: .semibold)).foregroundStyle(UI.text)
            Text(does).font(.system(size: 12)).foregroundStyle(UI.soft)
        }.fixedSize()
    }
}

struct Chip: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 11, weight: .medium)).foregroundStyle(UI.soft)
            .padding(.horizontal, 7).padding(.vertical, 3).background(UI.fill, in: RoundedRectangle(cornerRadius: 6, style: .continuous)).fixedSize()
    }
}

/// The record's cover, or a note when there is none.
struct Cover: View {
    let image: CGImage?
    let size: CGFloat
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
        Group {
            if let image { Image(decorative: image, scale: 2).resizable().interpolation(.high) } else {
                ZStack { UI.fillStrong; Image(systemName: "music.note").font(.system(size: size * 0.5, weight: .semibold)).foregroundStyle(UI.soft) }
            }
        }
        .frame(width: size, height: size).clipShape(shape)
    }
}

// ---------------------------------------------------------------------- the pages of other apps
// A row of one of those pages is a dark card; what can be pressed on it is lighter.
extension View {
    func rowCard(_ height: CGFloat = IslandState.toolRow, fill: Color = UI.fill) -> some View {
        frame(maxWidth: .infinity).frame(height: height).background(fill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct BackTitle: View {
    let title: String, back: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            RoundButton(symbol: "chevron.left", label: "Kembali", size: 28, glyph: 12, fill: UI.fill, run: back)
            Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(UI.text)
        }
    }
}

/// How it goes, in two or three words.
struct StatusDot: View {
    let words: String, tint: Tint
    init(_ s: (String, Tint)) { (words, tint) = s }
    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(tint.color).frame(width: 7, height: 7)
            Text(words).font(.system(size: 13)).foregroundStyle(UI.soft)
        }.accessibilityElement(children: .combine)
    }
}

/// The first card of a page. The button that leads on is white.
struct CardView: View {
    let card: RemoteCard
    var enabled = true, help = ""
    /// A second, quieter button before it.
    var also: RemoteCard.Button? = nil
    let press: (RemoteCard.Button) -> Void
    var body: some View {
        HStack(spacing: 18) {
            if card.busy { ProgressView().controlSize(.small).frame(width: 22) }
            if !card.big.isEmpty { Text(card.big).font(.system(size: 31, weight: .semibold).monospacedDigit()).foregroundStyle(UI.text).fixedSize().frame(minWidth: 72, alignment: .leading) }
            VStack(alignment: .leading, spacing: 2) {
                Text(card.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(UI.text).lineLimit(1)
                if !card.sub.isEmpty { Text(card.sub).font(.system(size: 12.5)).foregroundStyle(UI.soft).lineLimit(1) }
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                if let also { CapsuleButton(title: also.label) { press(also) } }
                if card.button != .none {
                    let first = card.button != .turn
                    CapsuleButton(title: card.button.label, fill: first ? .white.opacity(0.92) : UI.fillStrong, ink: first ? .black : UI.text) { press(card.button) }.disabled(!enabled).help(help)
                }
            }
        }.padding(.horizontal, 18).rowCard(IslandState.toolCard)
    }
}

struct Switch: View {
    let label: String, on: Bool
    var enabled = true
    let run: (Bool) -> Void
    var body: some View {
        Button { run(!on) } label: {
            Capsule().fill(on ? UI.green : UI.fillStrong).frame(width: 38, height: 23)
                .overlay(alignment: on ? .trailing : .leading) { Circle().fill(.white).padding(2).shadow(color: .black.opacity(0.25), radius: 1.5, y: 1) }
                .animation(.easeOut(duration: 0.15), value: on).contentShape(Capsule())
        }
        .buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(label).accessibilityValue(on ? "nyala" : "mati").accessibilityAddTraits(.isToggle)
    }
}

/// A switch with its name; the whole row flips it.
struct SwitchRow: View {
    let symbol: String, title: String, on: Bool
    var enabled = true, help = ""
    let run: (Bool) -> Void
    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(UI.text).frame(width: 18)
            Text(title).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(UI.text).lineLimit(1)
            Spacer(minLength: 0)
            Switch(label: title, on: on, enabled: enabled, run: run)
        }
        .padding(.horizontal, 14).rowCard().contentShape(Rectangle()).onTapGesture { if enabled { run(!on) } }.help(help)
    }
}

/// Something to do now, with the keys that do it from anywhere.
struct ActionTile: View {
    let symbol: String, title: String, keys: String
    var enabled = true, help = ""
    let run: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: run) {
            HStack(spacing: 9) {
                Image(systemName: symbol).font(.system(size: 12.5, weight: .semibold))
                Text(title).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
                Text(keys).font(.system(size: 11.5, weight: .medium)).foregroundStyle(UI.soft).padding(.horizontal, 6).padding(.vertical, 2.5).background(UI.fill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .foregroundStyle(UI.text).opacity(enabled ? 1 : 0.4)
            .rowCard(IslandState.toolButton, fill: enabled ? UI.fillStrong : UI.fill)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(over && enabled ? 0.06 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(Pressed()).disabled(!enabled).onHover { over = $0 }.help(help)
    }
}

/// One of a few.
struct Segments: View {
    let label: String, all: [Int], chosen: Int
    let run: (Int) -> Void
    var body: some View {
        HStack(spacing: 2) {
            ForEach(all, id: \.self) { n in
                Button { run(n) } label: {
                    Text("\(n)").font(.system(size: 13, weight: .semibold)).foregroundStyle(n == chosen ? UI.text : UI.soft).frame(width: 30, height: 23)
                        .background(n == chosen ? UI.fillStrong : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous)).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("\(label) \(n)").accessibilityAddTraits(n == chosen ? .isSelected : [])
            }
        }.padding(2).background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// A word that is on or off, in a row of them.
struct Pick: View {
    let title: String, on: Bool
    var help = ""
    let run: (Bool) -> Void
    var body: some View {
        Button { run(!on) } label: {
            Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(on ? .black : UI.soft).fixedSize()
                .padding(.horizontal, 12).frame(height: 27).background(on ? Color.white.opacity(0.92) : UI.fillStrong, in: Capsule()).contentShape(Capsule())
        }.buttonStyle(Pressed()).help(help).accessibilityLabel(title).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A row that opens a menu below itself.
struct MenuRow: View {
    let title: String, value: String
    let menu: () -> NSMenu
    @State private var over = false
    @State private var anchor = Anchor()
    final class Anchor { weak var view: NSView? }
    private struct Here: NSViewRepresentable {
        let anchor: Anchor
        func makeNSView(context: Context) -> NSView { let v = NSView(); anchor.view = v; return v }
        func updateNSView(_ v: NSView, context: Context) { anchor.view = v }
    }
    var body: some View {
        Button {
            guard let v = anchor.view, v.window != nil else { return }
            let m = menu()
            m.appearance = NSAppearance(named: .darkAqua)
            m.minimumWidth = 200
            m.popUp(positioning: nil, at: NSPoint(x: 0, y: v.isFlipped ? v.bounds.maxY + 5 : -5), in: v)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(UI.text)
                    Text(value).font(.system(size: 12)).foregroundStyle(UI.soft).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(UI.faint)
            }
            .padding(.horizontal, 14).rowCard(fill: over ? UI.fillHover : UI.fill).background(Here(anchor: anchor)).contentShape(Rectangle())
        }
        .buttonStyle(Pressed()).onHover { over = $0 }.accessibilityLabel(title).accessibilityValue(value)
    }
}

/// Words at the bottom of a page that do something.
struct FootLink: View {
    let title: String
    var color = UI.soft, enabled = true
    let run: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: run) {
            Text(title).font(.system(size: 12.5, weight: .medium)).foregroundStyle(over && enabled && color == UI.soft ? UI.text : color).opacity(enabled ? 1 : 0.5).frame(height: 28).contentShape(Rectangle())
        }.buttonStyle(Pressed()).disabled(!enabled).onHover { over = $0 }
    }
}
