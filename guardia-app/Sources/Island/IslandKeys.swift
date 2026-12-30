import Foundation

// What a key press means while the island is open. Pure, so it can be tested: the controller asks
// it for every key and passes on to the text field what comes back as nil.
enum IslandKeys {
    enum Action: Equatable {
        case back, run, openWith, copyPath, toShelf, reveal, newNote
        case move(Int)                    // rows: ±1; tiles: ±1 sideways, ±columns up and down
        case edit(Edit)                   // no main menu, so ⌘A ⌘C ⌘V ⌘X ⌘Z are passed on by hand
    }
    enum Edit: Equatable { case copy, paste, cut, selectAll, undo, redo }
    struct Context {
        var tiles = false                 // the home page with nothing typed: a grid
        var columns = 4
        var file = false                  // the selected row is a file, a folder or an app
        var alt = false                   // the selected row has something else on ⌘↵
        var textSelected = false          // some of the typed text is selected
        var typed = false                 // something is typed
        var composing = false             // an input method is in the middle of a word
        var notes = false                 // the notes page: a text editor
        var tool = false                  // the page of another app: buttons, no text and no rows
    }

    static let `return`: UInt16 = 36, enter: UInt16 = 76, esc: UInt16 = 53, left: UInt16 = 123, right: UInt16 = 124, down: UInt16 = 125, up: UInt16 = 126, tab: UInt16 = 48

    static func action(key: UInt16, chars: String, command: Bool, shift: Bool = false, control: Bool = false, _ c: Context) -> Action? {
        if c.composing { return nil }
        if key == esc { return .back }
        if c.tool { return nil }
        if command {
            switch chars.lowercased() {
            case "a": return .edit(.selectAll)
            case "v": return .edit(.paste)
            case "x": return .edit(.cut)
            case "z": return .edit(shift ? .redo : .undo)
            case "c": return c.file && !c.textSelected && !c.notes ? .copyPath : .edit(.copy)
            default: break
            }
        }
        if c.notes { return command && chars.lowercased() == "n" ? .newNote : nil }
        if key == `return` || key == enter { return command && (c.file || c.alt) ? .openWith : .run }
        if command {
            switch chars.lowercased() {
            case "l": return c.file ? .toShelf : nil
            case "r": return c.file ? .reveal : nil
            case "n": return c.typed ? .newNote : nil
            default: return nil
            }
        }
        switch key {
        case up: return .move(c.tiles ? -c.columns : -1)
        case down: return .move(c.tiles ? c.columns : 1)
        case left where c.tiles: return .move(-1)
        case right where c.tiles: return .move(1)
        case tab: return .move(shift ? -1 : 1)
        default: return nil
        }
    }

    /// The selection after a move: rows stop at the ends, tiles stay in the grid.
    static func moved(_ from: Int, by d: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let to = from + d
        return to >= 0 && to < count ? to : (abs(d) == 1 ? min(max(to, 0), count - 1) : from)
    }
}
