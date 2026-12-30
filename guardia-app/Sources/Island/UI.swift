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

enum Tint: Equatable {
    case text, soft, red, green, orange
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
    var fill = UI.fillStrong
    let run: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: run) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(UI.text).lineLimit(1)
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
