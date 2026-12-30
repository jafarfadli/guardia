import SwiftUI

// The transcript, what its menu bar icon could do and is wanted often: record, and what is heard and
// shown while it does. Styles, the list of recordings and summaries stay in the app's own window.
struct TranscriptPage: View {
    let s: IslandState
    unowned let c: IslandController
    private var now: Transcript.Now { s.transcript }
    private var st: TranscriptState { s.transcript.state }
    private func send(_ what: String, _ value: Any? = nil) { c.transcript?.app.send(what, value) }
    /// What opens a window of its own: the island makes room first.
    private func leave(_ then: () -> Void) { c.closeTool(); then() }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                BackTitle(title: "Transkrip") { c.back() }
                Spacer()
                if now.phase == .on { StatusDot(TranscriptText.status(st)) }
            }.padding(.horizontal, 18).frame(height: IslandState.toolHeader)
            VStack(spacing: 8) {
                if let r = s.recording { recording(r) } else { idle }
                if now.phase == .on { settings }
            }.padding(.horizontal, 12).padding(.bottom, 14)
            if now.runs {
                Rectangle().fill(UI.line).frame(height: 0.75)
                footer.frame(height: IslandState.footer - 0.75)
            }
        }
    }

    // ------------------------------------------------------------------ the card
    private func recording(_ r: IslandState.Recording) -> some View {
        HStack(spacing: 16) {
            Waves(tint: r.lacks ? .orange : .red, size: 30).frame(width: 40)
            VStack(alignment: .leading, spacing: 1) {
                Text(r.clock).font(.system(size: 20, weight: .semibold).monospacedDigit()).foregroundStyle(UI.text)
                Text(TranscriptText.below(st) { UI.width($0, 12.5, .regular) < 440 }).font(.system(size: 12.5)).foregroundStyle(UI.soft).lineLimit(1).truncationMode(.head)
            }
            Spacer(minLength: 8)
            RoundButton(symbol: "stop.fill", label: "Berhenti  ⌃⌥T", size: 46, glyph: 16, fill: UI.red) { send("live", false) }
        }.padding(.leading, 18).padding(.trailing, 14).rowCard(IslandState.toolCard)
    }

    private var idle: some View {
        let k = TranscriptText.card(now.phase, st)
        return CardView(card: k, press: press).overlay(alignment: .trailing) {
            if now.phase == .on, k.button == .none {
                RoundButton(symbol: "circle.fill", label: "Rekam  ⌃⌥T", size: 46, glyph: 18, fill: UI.red) { send("live", true) }.padding(.trailing, 14)
            }
        }
    }

    private func press(_ b: RemoteCard.Button) {
        switch b {
        case .start, .retry: c.transcript?.app.start()
        case .restart: c.transcript?.app.restart()
        case .allow: leave { send("allow") }
        case .settings: leave { send("settings") }
        default: break
        }
    }

    // ------------------------------------------------------------------ the settings
    private var settings: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                SwitchRow(symbol: "mic.fill", title: "Mikrofon", on: st.microphone, help: "Mikrofon  ⌃⌥V") { send("microphone", $0) }
                SwitchRow(symbol: "captions.bubble.fill", title: "Teks di layar", on: st.captions, help: "Teks di layar  ⌃⌥C") { send("captions", $0) }
            }
            HStack(spacing: 8) {
                MenuRow(title: "Dengarkan", value: TranscriptText.source(st), menu: sources)
                MenuRow(title: "Bahasa", value: TranscriptText.languages[st.language] ?? st.language, menu: languages)
                MenuRow(title: "Terjemahkan ke", value: TranscriptText.translation(st), menu: translations)
            }
            HStack(spacing: 8) {
                ActionTile(symbol: "bookmark.fill", title: "Tandai momen ini", keys: "⌃⌥B", enabled: s.recording != nil, help: "Momen yang ditandai mudah dicari lagi nanti") { send("mark") }
                ActionTile(symbol: "doc.text.fill", title: "Transkrip terakhir", keys: "⌃⌥E", enabled: st.last) { leave { send("last") } }
            }
        }
    }

    private func sources() -> NSMenu {
        let m = NSMenu()
        m.addItem(MenuItem("Semua suara di Mac ini", on: st.app == nil) { send("source", "") })
        m.addItem(.separator())
        for a in st.sources {
            let icon = NSRunningApplication.runningApplications(withBundleIdentifier: a.id).first?.icon
            let i = MenuItem(a.name, on: st.app == a.id, icon: icon) { send("source", a.id) }
            if a.playing { i.badge = NSMenuItemBadge(string: "berbunyi") } else if !a.running { i.badge = NSMenuItemBadge(string: "tidak jalan") }
            m.addItem(i)
        }
        if st.sources.isEmpty { m.addItem(NSMenuItem(title: "Belum ada app yang bersuara", action: nil, keyEquivalent: "")) }
        return m
    }
    private func languages() -> NSMenu {
        let m = NSMenu()
        for l in ["automatic", "indonesian", "english", "korean"] { m.addItem(MenuItem(TranscriptText.languages[l]!, on: st.language == l) { send("language", l) }) }
        return m
    }
    private func translations() -> NSMenu {
        let m = NSMenu()
        for t in ["english", "indonesian", "off"] { m.addItem(MenuItem(TranscriptText.translations[t]!, on: st.translate == t) { for o in TranscriptText.translate(to: t, st) { send(o.what, o.value) } }) }
        if st.translate != "off" {
            m.addItem(.separator())
            m.addItem(MenuItem("Bahasa Indonesia dan Inggris juga", on: st.translateAll) { send("translateAll", !st.translateAll) })
        }
        return m
    }

    private var footer: some View {
        HStack(spacing: 18) {
            if now.phase == .on {
                KeyHint(key: "⌃⌥T", does: "\(s.recording == nil ? "Rekam" : "Berhenti") dari mana saja")
                FootLink(title: "Buka jendela") { leave { send("window") } }
                FootLink(title: "Setelan lain…") { leave { send("settings") } }
            }
            Spacer()
            // a recording is ended with its own button, not by the way
            FootLink(title: "Matikan transkrip", color: UI.red, enabled: s.recording == nil) { c.transcript?.app.stop() }
        }.padding(.horizontal, 20)
    }
}

/// Sound that is being recorded.
struct Waves: View {
    let tint: Tint, size: CGFloat
    var body: some View {
        Image(systemName: "waveform").font(.system(size: size, weight: .semibold)).foregroundStyle(tint.color)
            .symbolEffect(.variableColor.iterative, options: .repeat(.continuous), isActive: !IslandRoot.still)
    }
}

/// The folded island with the pointer on it, while something is recorded.
struct RecordingPage: View {
    let s: IslandState
    unowned let c: IslandController
    var body: some View {
        if let r = s.recording {
            HStack(spacing: 13) {
                Waves(tint: r.lacks ? .orange : .red, size: 22).frame(width: 34)
                Text(r.clock).font(.system(size: 28, weight: .semibold).monospacedDigit()).foregroundStyle(UI.text).fixedSize()
                Text(r.source).font(.system(size: 13)).foregroundStyle(UI.soft).lineLimit(1)
                Spacer(minLength: 0)
                RoundButton(symbol: "bookmark.fill", label: "Tandai momen ini  ⌃⌥B", glyph: 12.5) { c.transcript?.app.send("mark") }
                RoundButton(symbol: "stop.fill", label: "Berhenti  ⌃⌥T", fill: UI.red) { c.transcript?.app.send("live", false) }
            }.padding(.horizontal, 17)
        }
    }
}
