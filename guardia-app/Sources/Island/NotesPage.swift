import SwiftUI

// The notes, all of them: the stickies of the board in a list, and the one that is open beside it,
// with its papers, pens and bin. The text itself is the same text view as on the board, placed over
// the page by the controller.
struct NotesPage: View {
    let s: IslandState
    unowned let c: IslandController
    static let side: CGFloat = 190, top: CGFloat = 52, tools: CGFloat = 36

    private struct Pen { let tag: String, symbol: String, name: String }
    private static let sizes = [Pen(tag: "kecil", symbol: "textformat.size.smaller", name: "Kecil"), Pen(tag: "besar", symbol: "textformat.size.larger", name: "Besar")]
    private static let ways = [Pen(tag: "tebal", symbol: "bold", name: "Tebal  ⌘B"), Pen(tag: "garis", symbol: "underline", name: "Garis bawah  ⌘U"), Pen(tag: "coret", symbol: "strikethrough", name: "Coret"),
                               Pen(tag: "lingkar", symbol: "circle", name: "Lingkari"), Pen(tag: "kotak", symbol: "square", name: "Beri kotak"), Pen(tag: "cetak", symbol: "textformat", name: "Huruf cetak")]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                list.frame(width: NotesPage.side).background(Color.white.opacity(0.035))
                Rectangle().fill(UI.line).frame(width: 0.75)
                VStack(spacing: 0) {
                    papers.frame(height: NotesPage.top)
                    pens.frame(height: NotesPage.tools)
                    Spacer(minLength: 0)
                }
            }
            Rectangle().fill(UI.line).frame(height: 0.75)
            HStack(spacing: 17) {
                KeyHint(key: "-", does: "Poin")
                KeyHint(key: "↵", does: "Baris baru")
                if s.noteList.count < Stickies.limit { KeyHint(key: "⌘N", does: "Sticky baru") }
                Spacer()
                if s.noteGone {
                    Text("Dibuang").font(.system(size: 12)).foregroundStyle(UI.soft)
                    Button { c.putBackNote() } label: { Text("Urungkan").font(.system(size: 12, weight: .semibold)).foregroundStyle(UI.text).contentShape(Rectangle()) }.buttonStyle(Pressed())
                } else { KeyHint(key: "esc", does: "Kembali") }
            }.padding(.horizontal, 20).frame(height: IslandState.footer)
        }
    }

    // ------------------------------------------------------------------ the list
    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                RoundButton(symbol: "chevron.left", label: "Kembali", size: 28, glyph: 12, fill: UI.fill) { c.back() }
                Text("Catatan").font(.system(size: 15, weight: .semibold)).foregroundStyle(UI.text)
                Spacer()
            }.padding(.leading, 14).frame(height: NotesPage.top)
            ScrollViewReader { at in
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(s.noteList) { row($0) }
                    }.padding(.horizontal, 8).padding(.bottom, 6)
                }.scrollIndicators(.never).onChange(of: s.noteOpen) { _, id in at.scrollTo(id) }
            }
            let full = s.noteList.count >= Stickies.limit
            Button { c.newNote() } label: {
                HStack(spacing: 5) {
                    if !full { Image(systemName: "plus").font(.system(size: 10, weight: .bold)) }
                    Text(full ? "Papan penuh, \(s.noteList.count) sticky" : "Sticky baru").font(.system(size: 12, weight: .semibold))
                }
                    .foregroundStyle(full ? UI.faint : UI.text).frame(maxWidth: .infinity).frame(height: 28).background(UI.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous)).contentShape(Rectangle())
            }.buttonStyle(Pressed()).disabled(full).padding(8)
        }
    }

    private func row(_ n: IslandState.Note) -> some View {
        let on = n.id == s.noteOpen
        return Button { c.selectNote(n.id) } label: {
            HStack(spacing: 9) {
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Color(nsColor: NSColor(hex: StickyPaper.colours[n.colour] ?? "#F0E4C8"))).frame(width: 12, height: 12)
                Text(n.name).font(.system(size: 13, weight: on ? .semibold : .regular)).foregroundStyle(on ? UI.text : UI.soft).lineLimit(1)
                Spacer(minLength: 0)
            }.padding(.horizontal, 10).frame(height: 30).background(on ? UI.fillStrong : .clear, in: RoundedRectangle(cornerRadius: 9, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(.plain).id(n.id).accessibilityAddTraits(on ? .isSelected : [])
    }

    // ------------------------------------------------------------------ the open one
    private var papers: some View {
        HStack(spacing: 7) {
            ForEach(Stickies.colours, id: \.self) { p in
                let on = p == s.notePaper
                Button { c.paperNote(p) } label: {
                    RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color(nsColor: NSColor(hex: StickyPaper.colours[p] ?? "#F0E4C8"))).frame(width: 18, height: 18)
                        .padding(3).overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(on ? UI.text : .clear, lineWidth: 1.5)).contentShape(Rectangle())
                }.buttonStyle(Pressed()).help("Kertas \(p)").accessibilityLabel("Kertas \(p)").accessibilityAddTraits(on ? .isSelected : [])
            }
            Spacer()
            RoundButton(symbol: "trash", label: "Buang", size: 28, glyph: 12, fill: UI.fill) { c.discardNote() }
        }.padding(.leading, 15).padding(.trailing, 14)
    }

    private var pens: some View {
        HStack(spacing: 1) {
            ForEach(NoteStyle.colours, id: \.self) { colour in
                let on = colour == "putih" ? s.noteTags.isDisjoint(with: NoteStyle.colours) : s.noteTags.contains(colour)
                button(colour == "putih" ? "Warna biasa" : colour.capitalizedFirst, on: on, tag: colour) { Circle().fill(Color(nsColor: NoteLook.island.pens[colour] ?? UI.nsText)).frame(width: 12, height: 12) }
            }
            divider
            ForEach(NotesPage.sizes, id: \.tag) { pen($0) }
            divider
            ForEach(NotesPage.ways, id: \.tag) { pen($0) }
            Spacer(minLength: 0)
        }.padding(.horizontal, 12)
    }

    private var divider: some View { Rectangle().fill(UI.line).frame(width: 1, height: 16).padding(.horizontal, 5) }
    private func pen(_ p: Pen) -> some View {
        button(p.name, on: s.noteTags.contains(p.tag), tag: p.tag) { Image(systemName: p.symbol).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(UI.text) }
    }
    private func button(_ name: String, on: Bool, tag: String, @ViewBuilder _ look: () -> some View) -> some View {
        Button { c.styleNotes(tag) } label: {
            look().frame(width: 28, height: 27).background(on ? UI.fillStrong : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(Pressed()).help(name).accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : [])
    }
}
