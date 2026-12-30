import SwiftUI

// The open island: the search field, and under it either what is running with the eight tiles, or
// one list. The text field itself is AppKit's and lies on top (IslandController places it).
struct SearchPage: View {
    let s: IslandState
    unowned let c: IslandController

    static let fieldX: CGFloat = 51
    /// Where the field starts, after the name of the list.
    static func fieldX(_ crumb: String?) -> CGFloat { crumb.map { 51 + UI.width($0, 16) + 14 } ?? fieldX }

    var body: some View {
        VStack(spacing: 0) {
            header
            if s.page == .home { HomePage(s: s, c: c) } else { RowsPage(s: s, c: c) }
        }
    }

    private var header: some View {
        ZStack(alignment: .leading) {
            if let crumb = s.crumb {
                RoundButton(symbol: "chevron.left", label: "Kembali", size: 28, glyph: 12, fill: UI.fill) { c.back() }.offset(x: 14)
                Text(crumb).font(.system(size: 16, weight: .semibold)).foregroundStyle(UI.text).fixedSize().offset(x: SearchPage.fieldX)
            } else {
                Image(systemName: "magnifyingglass").font(.system(size: 18, weight: .medium)).foregroundStyle(UI.soft).offset(x: 20)
            }
            if !s.typed {
                Text(s.placeholder).font(.system(size: s.crumb == nil ? 20 : 16)).foregroundStyle(UI.faint).lineLimit(1).offset(x: SearchPage.fieldX(s.crumb) + 3)
            }
        }
        .frame(width: IslandState.width, height: IslandState.header, alignment: .leading)
    }
}

struct HomePage: View {
    let s: IslandState
    unowned let c: IslandController
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !s.cards.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Sedang berjalan").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(UI.soft).frame(height: IslandState.label, alignment: .top).padding(.leading, 8)
                    HStack(spacing: 8) {
                        ForEach(s.cards, id: \.self) { k in
                            switch k {
                            case .recording: if let r = s.recording { recording(r) }
                            case .countdown: countdown
                            case .song: if let song = s.song { music(song) }
                            }
                        }
                    }
                }
            }
            VStack(spacing: 8) {
                ForEach(0..<2, id: \.self) { r in
                    HStack(spacing: 8) {
                        ForEach(0..<Launcher.columns, id: \.self) { k in
                            let i = r * Launcher.columns + k
                            if i < s.rows.count { Tile(command: s.rows[i], selected: s.selected == i) { c.run(i) } }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 12).padding(.bottom, 14)
    }

    private func recording(_ r: IslandState.Recording) -> some View {
        card {
            Waves(tint: r.lacks ? .orange : .red, size: 20).frame(width: 34)
            names("Merekam \(r.clock)", r.source)
        } control: {
            RoundButton(symbol: "stop.fill", label: "Hentikan rekaman", fill: UI.red) { c.transcript?.app.send("live", false) }
        }
    }

    private var countdown: some View {
        card {
            if let t = s.countdown {
                CountdownRing(t: t, size: 34)
                names(t.clock, t.name.capitalizedFirst)
            } else {
                Image(systemName: "moon.fill").font(.system(size: 17)).foregroundStyle(UI.green).frame(width: 34)
                names("Mode fokus", "Aktif")
            }
        } control: {
            RoundButton(symbol: "stop.fill", label: "Hentikan", fill: UI.red) { c.launcher?.stopTimer() }
        }
    }

    private func music(_ song: IslandState.Song) -> some View {
        card {
            Cover(image: song.cover, size: 36)
            names(song.title, song.artist)
        } control: {
            HStack(spacing: 6) {
                RoundButton(symbol: song.playing ? "pause.fill" : "play.fill", label: song.playing ? "Jeda" : "Putar") { c.actions.play() }
                RoundButton(symbol: "forward.fill", label: "Lagu berikutnya", glyph: 12) { c.actions.next() }
            }
        }
    }

    private func names(_ a: String, _ b: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(a).font(.system(size: 13.5, weight: .semibold).monospacedDigit()).foregroundStyle(UI.text).lineLimit(1)
            Text(b).font(.system(size: 12)).foregroundStyle(UI.soft).lineLimit(1)
        }
    }

    private func card(@ViewBuilder _ left: () -> some View, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 11) { left(); Spacer(minLength: 0); control() }
            .padding(.horizontal, 13).frame(maxWidth: .infinity).frame(height: IslandState.card)
            .background(UI.fill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct Tile: View {
    let command: Command, selected: Bool
    let run: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: run) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Image(systemName: command.icon.symbol).font(.system(size: 17, weight: .medium)).foregroundStyle(UI.text).frame(height: 20)
                    Spacer()
                    if !command.hint.isEmpty { Text(command.hint).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(command.hint == "aktif" ? UI.green : command.hint == "merekam" ? UI.red : UI.soft) }
                }
                Spacer(minLength: 0)
                Text(command.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(UI.text)
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .frame(maxWidth: .infinity).frame(height: IslandState.tile)
            .background(over || selected ? UI.fillHover : UI.fill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(UI.blue, lineWidth: selected ? 2 : 0))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(Pressed())
        .onHover { over = $0 }
        .accessibilityLabel(command.title)
    }
}

struct RowsPage: View {
    let s: IslandState
    unowned let c: IslandController
    var body: some View {
        VStack(spacing: 0) {
            if s.rows.isEmpty {
                Text(s.empty).font(.system(size: 13.5)).foregroundStyle(UI.soft).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 22).frame(height: IslandState.row)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        VStack(spacing: 0) {
                            ForEach(Array(s.rows.enumerated()), id: \.offset) { i, row in
                                RowView(command: row, selected: s.selected == i).overlay(RowMouse(index: i, controller: c)).id(i)
                            }
                        }
                    }
                    .scrollIndicators(s.rows.count > IslandState.visible ? .automatic : .never)
                    .scrollDisabled(s.rows.count <= IslandState.visible)
                    .frame(height: CGFloat(min(IslandState.visible, s.rows.count)) * IslandState.row)
                    .onChange(of: s.stepped) { proxy.scrollTo(s.selected) }
                }
            }
            Rectangle().fill(UI.line).frame(height: 0.75).padding(.top, 7.25)
            HStack(spacing: 17) {
                ForEach(Array(s.keys.enumerated()), id: \.offset) { _, k in KeyHint(key: k.key, does: k.does) }
                Spacer(minLength: 0)
                Text(s.notice).font(.system(size: 12)).foregroundStyle(UI.soft).lineLimit(1)
            }
            .padding(.horizontal, 20).frame(height: IslandState.footer)
        }
    }
}

struct RowView: View {
    let command: Command, selected: Bool
    var body: some View {
        HStack(spacing: 12) {
            icon.frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(command.title).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(UI.text).lineLimit(1).truncationMode(.middle)
                if !command.subtitle.isEmpty { Text(command.subtitle).font(.system(size: 12)).foregroundStyle(UI.soft).lineLimit(1) }
            }
            Spacer(minLength: 8)
            if !command.hint.isEmpty { Chip(text: command.hint) }
        }
        .padding(.horizontal, 12).frame(height: IslandState.row)
        .background(selected ? UI.fillHover : .clear, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .padding(.horizontal, 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var icon: some View {
        if command.files.count == 1, let f = command.files.first {
            Image(nsImage: FileActions.icon(f, folder: command.folder)).resizable().interpolation(.high)
        } else {
            Image(systemName: command.icon.symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(UI.text)
                .frame(width: 30, height: 30).background(UI.fillStrong, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }
}

/// The mouse on a row: moving selects, a click runs, a drag takes the file out, a right click
/// opens the menu. AppKit's, because SwiftUI's drag can't tell when it began or ended.
struct RowMouse: NSViewRepresentable {
    let index: Int
    unowned let controller: IslandController
    func makeNSView(context: Context) -> Catcher { Catcher() }
    func updateNSView(_ v: Catcher, context: Context) { v.index = index; v.controller = controller; controller.rowViews.setObject(v, forKey: index as NSNumber) }

    final class Catcher: NSView {
        var index = 0
        weak var controller: IslandController?
        private var press: NSPoint?
        private var area: NSTrackingArea?
        override var isFlipped: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let area { removeTrackingArea(area) }
            let t = NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self)
            addTrackingArea(t); area = t
        }
        // moving, not entering: a list that appears or scrolls under a still pointer changes nothing
        override func mouseMoved(with event: NSEvent) { controller?.point(at: index) }
        override func mouseDown(with event: NSEvent) { press = event.locationInWindow; controller?.point(at: index) }
        override func mouseDragged(with event: NSEvent) {
            guard let p = press, hypot(event.locationInWindow.x - p.x, event.locationInWindow.y - p.y) > 4 else { return }
            press = nil
            controller?.drag(index, event: event)
        }
        override func mouseUp(with event: NSEvent) {
            guard press != nil else { return }
            press = nil
            controller?.point(at: index)
            if event.modifierFlags.contains(.command) { controller?.perform(.openWith) } else { controller?.run(index) }
        }
        override func rightMouseDown(with event: NSEvent) { controller?.point(at: index); controller?.showMenu(index, at: convert(event.locationInWindow, from: nil), in: self) }
    }
}
