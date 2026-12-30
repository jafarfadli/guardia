import SwiftUI

// The island on the desktop and over every app: folded, and the small pages it opens by itself.
struct IslandRoot: View {
    let s: IslandState
    unowned let c: IslandController

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: s.radius, style: .continuous)
        VStack(spacing: 0) {
            // the strip above the folded island: almost nothing to see, but the pointer pushed
            // against the top of the screen still hits it
            Color.black.opacity(s.page.open ? 0 : 0.02).frame(width: s.size.width, height: s.gap).onTapGesture { c.clicked() }
            ZStack(alignment: .top) { page }
                .frame(width: s.size.width, height: s.size.height, alignment: .top)
                .background(s.page.open ? UI.back : .black)
                .clipShape(shape)
                .overlay(shape.strokeBorder(UI.edge, lineWidth: 0.75))
                .contentShape(shape)
                .onTapGesture { c.clicked() }
                .shadow(color: .black.opacity(s.page.open ? 0.5 : 0.3), radius: s.page.open ? 24 : 7, y: s.page.open ? 12 : 3)
            Spacer(minLength: 0)
        }
        .frame(width: IslandController.stage.width, height: IslandController.stage.height, alignment: .top)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .fontDesign(.default)
    }

    /// Pictures of the island are taken without its movement.
    static var still = false
    private static var swap: AnyTransition { still ? .identity : moving }
    private static let moving: AnyTransition = .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.06)), removal: .opacity.animation(.easeOut(duration: 0.1)))

    @ViewBuilder private var page: some View {
        // each page keeps its own width while the shape round it grows
        let size = s.size(of: s.page, hover: false)
        switch s.page {
        case .status: Pill(parts: s.pill).transition(IslandRoot.swap)
        case .music: MusicPage(s: s, c: c).frame(width: size.width, height: size.height).transition(IslandRoot.swap)
        case .timer: TimerPage(s: s, c: c).frame(width: size.width, height: size.height).transition(IslandRoot.swap)
        case .recording: RecordingPage(s: s, c: c).frame(width: size.width, height: size.height).transition(IslandRoot.swap)
        case .toast:
            HStack(spacing: 11) {
                Image(systemName: s.toast.symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(s.toast.tint.color)
                Text(s.toast.text).font(.system(size: 14, weight: .semibold)).foregroundStyle(UI.text).lineLimit(1)
            }.padding(.horizontal, 20).frame(width: size.width, height: size.height).transition(IslandRoot.swap)
        case .ring: RingPage(s: s, c: c).frame(width: size.width, height: size.height).transition(IslandRoot.swap)
        case .drop: DropPage(s: s).frame(width: size.width, height: size.height).transition(IslandRoot.swap)
        case .dragging:
            HStack(spacing: 8) {
                Image(systemName: "hand.draw.fill").font(.system(size: 13)).foregroundStyle(UI.soft)
                Text(IslandState.dragText).font(.system(size: 13, weight: .semibold)).foregroundStyle(UI.text)
            }.frame(width: size.width, height: size.height).transition(IslandRoot.swap)
        case .home, .list: SearchPage(s: s, c: c).frame(width: IslandState.width).transition(IslandRoot.swap)
        case .notes: NotesPage(s: s, c: c).frame(width: size.width, height: size.height).transition(IslandRoot.swap)
        case .chess: ChessPage(s: s, c: c).frame(width: size.width, height: size.height, alignment: .top).transition(IslandRoot.swap)
        case .transcript: TranscriptPage(s: s, c: c).frame(width: size.width, height: size.height, alignment: .top).transition(IslandRoot.swap)
        }
    }
}

struct Pill: View {
    let parts: [IslandState.Part]
    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, p in
                switch p {
                case .cover(let img): Cover(image: img, size: 18)
                case let .symbol(name, tint): Image(systemName: name).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(tint.color).frame(width: 16)
                case .dot(let tint): Circle().fill(tint.color).frame(width: 9, height: 9)
                case let .text(t, tint, _):
                    Text(t).font(.system(size: 13, weight: .semibold).monospacedDigit()).foregroundStyle(tint.color).lineLimit(1).frame(width: p.width, alignment: .leading)
                }
            }
        }.frame(maxHeight: .infinity)
    }
}

struct MusicPage: View {
    let s: IslandState
    unowned let c: IslandController
    private func clock(_ t: Double) -> String { String(format: "%d:%02d", Int(t) / 60, Int(t) % 60) }
    var body: some View {
        if let song = s.song {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Cover(image: song.cover, size: 50)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(song.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(UI.text).lineLimit(1)
                        Text(song.artist).font(.system(size: 13)).foregroundStyle(UI.soft).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 9) {
                    Text(clock(s.position)).frame(width: 34, alignment: .leading)
                    Bar(part: song.duration > 0 ? s.position / song.duration : 0, color: UI.text)
                    Text(clock(song.duration)).frame(width: 34, alignment: .trailing)
                }.font(.system(size: 11, weight: .medium).monospacedDigit()).foregroundStyle(UI.soft).padding(.top, 9)
                HStack(spacing: 22) {
                    RoundButton(symbol: "backward.fill", label: "Lagu sebelumnya", size: 32, glyph: 15, fill: .clear) { c.actions.prev() }
                    RoundButton(symbol: song.playing ? "pause.fill" : "play.fill", label: song.playing ? "Jeda" : "Putar", size: 36, glyph: 20, fill: .clear) { c.actions.play() }
                    RoundButton(symbol: "forward.fill", label: "Lagu berikutnya", size: 32, glyph: 15, fill: .clear) { c.actions.next() }
                }.padding(.top, 2)
            }.padding(.horizontal, 18)
        }
    }
}

struct Bar: View {
    let part: Double, color: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(UI.fillStrong)
                Capsule().fill(color).frame(width: max(4, g.size.width * min(1, max(0, part))))
            }
        }.frame(height: 4)
    }
}

/// The time left as a ring that empties, its kind in the middle.
struct CountdownRing: View {
    let t: IslandState.Countdown
    var size: CGFloat = 40
    var body: some View {
        ZStack {
            Circle().stroke(UI.orange.opacity(0.25), lineWidth: 3.5)
            Circle().trim(from: 0, to: max(0.002, 1 - t.part)).stroke(UI.orange, style: StrokeStyle(lineWidth: 3.5, lineCap: .round)).rotationEffect(.degrees(-90))
            Image(systemName: t.focus ? "moon.fill" : "timer").font(.system(size: size * 0.36, weight: .semibold)).foregroundStyle(UI.orange)
        }.frame(width: size, height: size)
    }
}

struct TimerPage: View {
    let s: IslandState
    unowned let c: IslandController
    var body: some View {
        if let t = s.countdown {
            HStack(spacing: 13) {
                CountdownRing(t: t)
                Text(t.clock).font(.system(size: 28, weight: .semibold).monospacedDigit()).foregroundStyle(UI.text).fixedSize()
                Text(t.name).font(.system(size: 13)).foregroundStyle(UI.soft).lineLimit(1)
                Spacer(minLength: 0)
                RoundButton(symbol: "stop.fill", label: "Hentikan", fill: UI.red) { c.launcher?.stopTimer() }
            }.padding(.horizontal, 17)
        }
    }
}

struct RingPage: View {
    let s: IslandState
    unowned let c: IslandController
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "bell.fill").font(.system(size: 19, weight: .semibold)).foregroundStyle(.black)
                .symbolEffect(.wiggle, options: .repeat(.periodic(delay: 1)), isActive: true)
                .frame(width: 42, height: 42).background(UI.orange, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(s.ringing.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(UI.text).lineLimit(1)
                Text(s.ringing.subtitle).font(.system(size: 13)).foregroundStyle(UI.soft).lineLimit(1)
            }
            Spacer(minLength: 4)
            if let a = s.ringing.action { CapsuleButton(title: a) { c.ringing?.action?.run() } }
            CapsuleButton(title: "Matikan", fill: UI.red) { c.ringing?.dismiss() }
        }.padding(.horizontal, 17)
    }
}

struct DropPage: View {
    let s: IslandState
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "tray.and.arrow.down.fill").font(.system(size: 24, weight: .medium)).foregroundStyle(UI.text)
            VStack(alignment: .leading, spacing: 2) {
                Text("Lepaskan untuk taruh di Laci").font(.system(size: 14, weight: .semibold)).foregroundStyle(UI.text)
                Text("\(s.dropping) file" + (s.inShelf > 0 ? " · sudah ada \(s.inShelf)" : "")).font(.system(size: 12.5)).foregroundStyle(UI.soft)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(UI.blue.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(UI.blue, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
        .padding(9)
    }
}
