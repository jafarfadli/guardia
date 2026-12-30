import SwiftUI

// Chess, everything its menu bar icon could do: how it stands and the move at the top, what helps
// with the position under it, then what is drawn on the board. While it can't work the page is only
// the card, which says why and has the button that helps.
struct ChessPage: View {
    let s: IslandState
    unowned let c: IslandController
    private var now: Chess.Now { s.chess }
    private var st: ChessState { s.chess.state }
    private func send(_ what: String, _ value: Any? = nil, name: String? = nil) { c.chess?.app.send(what, value, name: name) }

    var body: some View {
        VStack(spacing: 0) {
            header.frame(height: IslandState.toolHeader)
            VStack(spacing: 8) {
                card
                if now.works { settings }
            }.padding(.horizontal, 12).padding(.bottom, 14)
            if now.runs {
                Rectangle().fill(UI.line).frame(height: 0.75)
                footer.frame(height: IslandState.footer - 0.75)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            RoundButton(symbol: "chevron.left", label: "Kembali", size: 28, glyph: 12, fill: UI.fill) { c.back() }
            Text("Catur").font(.system(size: 16, weight: .semibold)).foregroundStyle(UI.text)
            Spacer()
            if now.works {
                let (words, tint) = ChessText.status(st)
                HStack(spacing: 8) {
                    Circle().fill(tint.color).frame(width: 7, height: 7)
                    Text(words).font(.system(size: 13)).foregroundStyle(UI.soft)
                }.accessibilityElement(children: .combine)
                Switch(label: "Baca papan", on: st.live) { send("live", $0) }.help("Baca papan  ⌃⌥Z").padding(.leading, 4)
            }
        }.padding(.leading, 18).padding(.trailing, 18)
    }

    // ------------------------------------------------------------------ the card
    private var card: some View {
        let k = ChessText.card(now.phase, st)
        return HStack(spacing: 18) {
            if k.busy { ProgressView().controlSize(.small).frame(width: 22) }
            if !k.big.isEmpty { Text(k.big).font(.system(size: 31, weight: .semibold).monospacedDigit()).foregroundStyle(UI.text).fixedSize().frame(minWidth: 72, alignment: .leading) }
            VStack(alignment: .leading, spacing: 2) {
                Text(k.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(UI.text).lineLimit(1)
                if !k.sub.isEmpty { Text(k.sub).font(.system(size: 12.5)).foregroundStyle(UI.soft).lineLimit(1) }
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                // once it is allowed, chess has to start again to see the screen
                if k.button == .permission { CapsuleButton(title: ChessText.Card.Button.restart.label) { press(.restart) } }
                if k.button != .none {
                    let first = k.button != .turn
                    CapsuleButton(title: k.button.label, fill: first ? .white.opacity(0.92) : UI.fillStrong, ink: first ? .black : UI.text) { press(k.button) }
                        .disabled(k.button == .turn && !st.canSwitch).help(k.button == .turn ? "Ganti giliran  ⌃⌥X" : "")
                }
            }
        }.padding(.horizontal, 18).rowCard(IslandState.toolCard)
    }

    private func press(_ b: ChessText.Card.Button) {
        switch b {
        case .start, .retry: c.chess?.app.start()
        case .restart: c.chess?.app.restart()
        case .permission: leave { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!) }
        case .turn: send("switchTurn")
        case .window: leave { send("window") }
        case .addTheme: leave { send("addTheme") }
        case .live: send("live", true)
        case .none: break
        }
    }
    /// What opens a window of its own: the island makes room first.
    private func leave(_ then: () -> Void) { c.closeTool(); then() }

    // ------------------------------------------------------------------ the settings
    private var settings: some View {
        VStack(spacing: 8) {
            pair {
                ActionTile(symbol: "lightbulb.fill", title: "Petunjuk", keys: "⌃⌥S", enabled: st.canHint, help: st.hints ? "Bidaknya dulu, lalu langkahnya" : "Untuk “Petunjuk dulu”") { send("nextHint") }
                ActionTile(symbol: "forward.fill", title: "Langkah berikutnya", keys: "⌃⌥W", enabled: st.canStep, help: "Kelanjutan langkah terbaik, digambar di papan") { send("nextMoves") }
            }
            pair {
                SwitchRow(symbol: "arrow.up.right", title: "Panah di papan", on: st.arrows, enabled: st.arrowsWork, help: "Panah di papan  ⌃⌥A") { send("arrows", $0) }
                SwitchRow(symbol: "eye.fill", title: "Petunjuk dulu", on: st.hints, help: "Langkahnya disembunyikan sampai kamu minta") { send("hints", $0) }
            }
            row("Langkah bagus") { Segments(label: "Langkah bagus", all: [1, 2, 3], chosen: st.good) { send("option", $0, name: "multipv") } }
            row("Tampilkan") {
                HStack(spacing: 6) {
                    Pick(title: "Ancaman", on: st.threats, help: "Ancaman lawan") { send("option", $0, name: "threats") }
                    Pick(title: "Evaluasi", on: st.evaluation, help: "Nilai posisi") { send("option", $0, name: "evaluation") }
                    Pick(title: "Alasan", on: st.reasons, help: "Alasan langkah terbaik") { send("option", $0, name: "reasons") }
                    Pick(title: "Tanda", on: st.marks, help: "Tanda pada langkah yang bagus dan yang jelek") { send("option", $0, name: "marks") }
                }
            }
            pair {
                MenuRow(title: "Tema papan", value: st.theme.isEmpty ? "Belum dipilih" : st.theme, menu: themes)
                MenuRow(title: "Kelanjutan", value: "\(st.moves) langkah, \(st.atOnce ? "sekaligus" : "satu per satu")", menu: moves)
            }
        }
    }

    private func pair(@ViewBuilder _ two: () -> some View) -> some View { HStack(spacing: 8, content: two) }
    private func row(_ title: String, @ViewBuilder _ control: () -> some View) -> some View {
        HStack {
            Text(title).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(UI.text)
            Spacer()
            control()
        }.padding(.horizontal, 14).rowCard()
    }

    private func item(_ title: String, _ on: Bool, _ act: @escaping () -> Void) -> NSMenuItem { let i = MenuItem(title, act); i.state = on ? .on : .off; return i }
    private func themes() -> NSMenu {
        let m = NSMenu()
        for t in st.themes { m.addItem(item(t, t == st.theme) { send("theme", t) }) }
        m.addItem(.separator())
        m.addItem(MenuItem("Tambah tema…") { leave { send("addTheme") } })
        return m
    }
    private func moves() -> NSMenu {
        let m = NSMenu()
        for n in [2, 4, 6] { m.addItem(item("\(n) langkah", n == st.moves) { send("option", n, name: "line_moves") }) }
        m.addItem(.separator())
        m.addItem(item("Satu per satu", !st.atOnce) { send("option", false, name: "line_at_once") })
        m.addItem(item("Sekaligus", st.atOnce) { send("option", true, name: "line_at_once") })
        return m
    }

    private var footer: some View {
        HStack(spacing: 18) {
            if now.phase == .on {
                FootLink(title: "Lapor salah baca", enabled: st.canReport) { leave { send("report") } }.help("Simpan gambar papan yang salah dibaca  ⌃⌥R")
                FootLink(title: "Buka jendela") { leave { send("window") } }
                FootLink(title: "Setelan catur") { leave { send("settings") } }
            }
            Spacer()
            FootLink(title: "Matikan catur", color: UI.red) { c.chess?.app.stop() }
        }.padding(.horizontal, 20)
    }
}
