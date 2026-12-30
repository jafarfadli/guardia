import SwiftUI

// The notes page: a line per point, with the pens above it. The text itself is AppKit's text view,
// placed over the page by the controller.
struct NotesPage: View {
    let s: IslandState
    unowned let c: IslandController

    private struct Pen { let tag: String, symbol: String, name: String }
    private static let sizes = [Pen(tag: "kecil", symbol: "textformat.size.smaller", name: "Kecil"), Pen(tag: "besar", symbol: "textformat.size.larger", name: "Besar")]
    private static let ways = [Pen(tag: "tebal", symbol: "bold", name: "Tebal"), Pen(tag: "garis", symbol: "underline", name: "Garis bawah"), Pen(tag: "coret", symbol: "strikethrough", name: "Coret"),
                               Pen(tag: "lingkar", symbol: "circle", name: "Lingkari"), Pen(tag: "kotak", symbol: "square", name: "Beri kotak"), Pen(tag: "cetak", symbol: "textformat", name: "Huruf cetak")]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                RoundButton(symbol: "chevron.left", label: "Kembali", size: 28, glyph: 12, fill: UI.fill) { c.back() }
                Text("Catatan").font(.system(size: 16, weight: .semibold)).foregroundStyle(UI.text)
                Spacer()
                Text("Tampil di papan tulis kamar").font(.system(size: 12)).foregroundStyle(UI.soft)
            }.padding(.horizontal, 14).padding(.trailing, 6).frame(height: 54)
            HStack(spacing: 4) {
                ForEach(NoteStyle.colours, id: \.self) { colour in
                    let on = colour == "putih" ? s.noteTags.isDisjoint(with: NoteStyle.colours) : s.noteTags.contains(colour)
                    button(colour.capitalizedFirst, on: on, tag: colour) { Circle().fill(Color(nsColor: NoteStyle.ink(colour))).frame(width: 13, height: 13) }
                }
                divider
                ForEach(NotesPage.sizes, id: \.tag) { pen($0) }
                divider
                ForEach(NotesPage.ways, id: \.tag) { pen($0) }
                Spacer()
            }.padding(.horizontal, 14).frame(height: 34)
            ZStack(alignment: .topLeading) {
                Color.clear
                if s.noteEmpty { Text("- tulis satu poin per baris").font(.system(size: 14.5)).foregroundStyle(UI.faint).padding(.leading, IslandState.noteText.minX).padding(.top, 14) }
            }
            Rectangle().fill(UI.line).frame(height: 0.75)
            HStack(spacing: 17) {
                KeyHint(key: "-", does: "Poin")
                KeyHint(key: "x", does: "Selesai")
                KeyHint(key: "#", does: "Judul")
                Spacer()
                KeyHint(key: "esc", does: "Kembali")
            }.padding(.horizontal, 20).frame(height: IslandState.footer)
        }
    }

    private var divider: some View { Rectangle().fill(UI.line).frame(width: 1, height: 16).padding(.horizontal, 5) }
    private func pen(_ p: Pen) -> some View {
        button(p.name, on: s.noteTags.contains(p.tag), tag: p.tag) { Image(systemName: p.symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(UI.text) }
    }
    private func button(_ name: String, on: Bool, tag: String, @ViewBuilder _ look: () -> some View) -> some View {
        Button { c.styleNotes(tag) } label: {
            look().frame(width: 30, height: 28).background(on ? UI.fillStrong : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(Pressed()).help(name).accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : [])
    }
}
