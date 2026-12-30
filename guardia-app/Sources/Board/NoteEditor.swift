import AppKit

// The text view of both places a note is written in: on its sticky and in the island. TextKit 1,
// because the boxes, rings and lines are drawn from the layout. "- " at the start of a line makes a
// box; Return makes the next one, and ends the list on an empty point; Backspace at the start of a
// point takes its box off; a click on a box ticks it.
final class NoteTextView: NSTextView {
    var look = NoteLook() { didSet { repaint() } }
    /// The note as it goes in the file.
    var onText: ((String) -> Void)?
    var onPens: ((Set<String>) -> Void)?
    var onDone: (() -> Void)?
    var hint = "Judul"
    private let store = NSTextStorage()         // nobody else holds on to it

    init(width: CGFloat) {
        let lm = NSLayoutManager(), box = NSTextContainer(size: NSSize(width: width, height: .greatestFiniteMagnitude))
        store.addLayoutManager(lm)
        lm.addTextContainer(box)
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 10), textContainer: box)
        box.lineFragmentPadding = 0
        box.widthTracksTextView = true
        drawsBackground = false
        isRichText = true; importsGraphics = false; usesFontPanel = false; usesRuler = false
        allowsUndo = true
        isAutomaticQuoteSubstitutionEnabled = false; isAutomaticDashSubstitutionEnabled = false; isAutomaticTextReplacementEnabled = false
        isAutomaticSpellingCorrectionEnabled = false; isContinuousSpellCheckingEnabled = false; isAutomaticDataDetectionEnabled = false; isAutomaticLinkDetectionEnabled = false
        isVerticallyResizable = true; isHorizontallyResizable = false
        minSize = NSSize(width: 0, height: 0); maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        autoresizingMask = [.width]
    }
    override init(frame: NSRect, textContainer: NSTextContainer?) { super.init(frame: frame, textContainer: textContainer) }
    required init?(coder: NSCoder) { fatalError("not from a nib") }

    // ------------------------------------------------------------------ the note in it
    var text: String { NoteStyle.save(store) }

    func show(_ text: String) {
        store.setAttributedString(NoteStyle.open(text))
        undoManager?.removeAllActions(withTarget: store)
        breakUndoCoalescing()
        repaint()
        setSelectedRange(NSRange(location: store.length, length: 0))
    }

    /// What its words need, in its own points.
    var needs: CGFloat {
        guard let lm = layoutManager, let box = textContainer else { return 0 }
        lm.ensureLayout(for: box)
        return max(lm.usedRect(for: box).maxY, lm.extraLineFragmentRect.maxY)
    }

    private func repaint() {
        guard !hasMarkedText() else { return }
        look.paint(store)
        insertionPointColor = look.text
        selectedTextAttributes = [.backgroundColor: look.select]
        hand()
        needsDisplay = true
    }

    /// The next letter gets the look of its line, and the pens of the letter before it.
    private func hand() {
        let s = string as NSString, sel = selectedRange(), line = s.lineRange(for: NSRange(location: min(sel.location, s.length), length: 0))
        let words = s.substring(with: line).trimmingCharacters(in: .newlines), first = line.location == 0
        var a = look.typing(NoteLook.kind(words, first: first), next: [])
        if sel.location - line.location > NoteStyle.body(words), sel.location <= s.length, let t = store.attribute(.noteTags, at: sel.location - 1, effectiveRange: nil) as? String {
            a = look.typing(NoteLook.kind(words, first: first), next: NoteStyle.tags(t))
            a[.noteTags] = t
        }
        typingAttributes = a
    }

    override func didChangeText() {
        super.didChangeText()
        guard !hasMarkedText() else { return }
        repaint()
        onText?(text)
        onPens?(pens)
    }
    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        guard !stillSelecting, !hasMarkedText() else { return }
        hand()
        onPens?(pens)
    }

    // ------------------------------------------------------------------ the pens
    var pens: Set<String> { Set(NoteStyle.active(store, selectedRange())) }

    func pen(_ tag: String) {
        let sel = selectedRange()
        guard let r = NoteStyle.apply(tag, to: store, sel, dry: true) else {
            // an empty line: the pen is in hand for what comes
            let had = NoteStyle.tags(typingAttributes[.noteTags] as? String), now = NoteStyle.with(had, tag, on: !had.contains(tag))
            let s = string as NSString, line = s.lineRange(for: NSRange(location: min(sel.location, s.length), length: 0))
            var a = look.typing(NoteLook.kind(s.substring(with: line).trimmingCharacters(in: .newlines), first: line.location == 0), next: now)
            if !now.isEmpty { a[.noteTags] = now.joined(separator: " ") }
            typingAttributes = a
            onPens?(Set(now))
            return
        }
        guard shouldChangeText(in: r, replacementString: nil) else { return }
        _ = NoteStyle.apply(tag, to: store, sel)
        didChangeText()
    }

    // ------------------------------------------------------------------ keys
    private func here() -> (line: NSRange, text: String, first: Bool) {
        let s = string as NSString, r = s.lineRange(for: NSRange(location: selectedRange().location, length: 0))
        let t = s.substring(with: r).trimmingCharacters(in: .newlines)
        return (NSRange(location: r.location, length: (t as NSString).length), t, r.location == 0)
    }

    override func insertNewline(_ sender: Any?) {
        let l = here()
        guard selectedRange().length == 0 else { super.insertNewline(sender); return }
        let (insert, unbox) = NoteLines.onReturn(l.text, first: l.first)
        if unbox { insertText("", replacementRange: l.line); return }
        // the next line starts with a clean pen
        typingAttributes[.noteTags] = nil
        insertText(insert, replacementRange: selectedRange())
    }

    override func deleteBackward(_ sender: Any?) {
        let l = here(), sel = selectedRange()
        if sel.length == 0, l.text.hasPrefix("☐") || l.text.hasPrefix("☑"), sel.location - l.line.location <= 2, !l.first {
            insertText("", replacementRange: NSRange(location: l.line.location, length: min(2, l.line.length)))
            return
        }
        super.deleteBackward(sender)
    }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        super.insertText(string, replacementRange: replacementRange)
        guard (string as? String) == " " || (string as? NSAttributedString)?.string == " " else { return }
        let l = here(), at = selectedRange().location - l.line.location
        guard !l.first, at == 2, let box = NoteLines.boxed((l.text as NSString).substring(to: 2)) else { return }
        super.insertText(box, replacementRange: NSRange(location: l.line.location, length: 2))
    }

    override func insertTab(_ sender: Any?) {}
    override func cancelOperation(_ sender: Any?) { onDone?() }

    // no main menu, so the editing keys are passed on by hand
    override func performKeyEquivalent(with e: NSEvent) -> Bool {
        guard window?.firstResponder === self, e.modifierFlags.contains(.command), !e.modifierFlags.contains(.control), !e.modifierFlags.contains(.option) else { return super.performKeyEquivalent(with: e) }
        switch (e.charactersIgnoringModifiers ?? "").lowercased() {
        case "a": selectAll(nil)
        case "c": copy(nil)
        case "x": cut(nil)
        case "v": paste(nil)
        case "z": if e.modifierFlags.contains(.shift) { undoManager?.redo() } else { undoManager?.undo() }
        case "b": pen("tebal")
        case "u": pen("garis")
        case "\r": onDone?()
        default: return super.performKeyEquivalent(with: e)
        }
        return true
    }

    // ------------------------------------------------------------------ in and out
    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] { [.string] }
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }
    override func pasteAsPlainText(_ sender: Any?) {
        guard let t = NSPasteboard.general.string(forType: .string) else { return }
        // lines that are points stay points
        let clean = t.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        insertText(clean.contains("\n") ? NoteLines.shown(clean, title: false) : clean, replacementRange: selectedRange())
    }
    override func writeSelection(to pb: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool {
        pb.declareTypes([.string], owner: nil)
        return pb.setString(NoteLines.stored((string as NSString).substring(with: selectedRange()), title: false), forType: .string)
    }
    override var writablePasteboardTypes: [NSPasteboard.PasteboardType] { [.string] }

    // ------------------------------------------------------------------ boxes
    override func mouseDown(with e: NSEvent) {
        let p = convert(e.locationInWindow, from: nil)
        if let i = box(at: p) {
            let r = NSRange(location: i, length: 1), done = (string as NSString).substring(with: r) == "☑", sel = selectedRange()
            insertText(done ? "☐" : "☑", replacementRange: r)
            setSelectedRange(sel)
            return
        }
        super.mouseDown(with: e)
    }

    private func box(at p: CGPoint) -> Int? {
        guard let lm = layoutManager else { return nil }
        let o = textContainerOrigin
        var hit: Int?
        store.enumerateAttribute(.noteBox, in: NSRange(location: 0, length: store.length)) { v, r, stop in
            guard v != nil, look.boxRect(lm, char: r.location).offsetBy(dx: o.x, dy: o.y).insetBy(dx: -5, dy: -5).contains(p) else { return }
            hit = r.location; stop.pointee = true
        }
        return hit
    }

    // ------------------------------------------------------------------ drawing
    override func draw(_ dirty: NSRect) {
        super.draw(dirty)
        guard let lm = layoutManager, let box = textContainer, let ctx = NSGraphicsContext.current?.cgContext else { return }
        look.decorate(lm, box, at: textContainerOrigin, glyphs: lm.glyphRange(for: box), in: ctx)
        let s = string as NSString
        if s.length == 0 || s.range(of: "\n").location == 0 {
            let a = look.typing(.title, next: []).merging([.foregroundColor: look.soft.withAlphaComponent(look.soft.alphaComponent * 0.8)]) { $1 }
            hint.draw(at: textContainerOrigin, withAttributes: a)
        }
    }
    override func setNeedsDisplay(_ rect: NSRect, avoidAdditionalLayout flag: Bool) { super.setNeedsDisplay(bounds, avoidAdditionalLayout: flag) }
}
