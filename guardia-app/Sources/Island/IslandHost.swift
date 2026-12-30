import SwiftUI

// A panel that can take the keyboard without making Guardia the active app (like Spotlight),
// but only while the island is open.
final class IslandPanel: NSPanel {
    var acceptsKeys = false
    override var canBecomeKey: Bool { acceptsKeys }
}

/// SwiftUI inside a panel that is almost never the key window: the first click counts.
final class IslandHosting: NSHostingView<IslandRoot> {
    weak var controller: IslandController?
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func rightMouseDown(with event: NSEvent) { if controller?.state.page.open == false { controller?.onMenu?() } }
}

// The panel's content: a stage of one fixed size, hung from the middle of the top edge, that the
// panel shows more or less of. So the panel can grow and shrink without anything on it moving.
final class IslandHost: NSView {
    weak var controller: IslandController?
    let stage = Flipped(frame: CGRect(origin: .zero, size: IslandController.stage))
    final class Flipped: NSView { override var isFlipped: Bool { true } }
    private var area: NSTrackingArea?

    override init(frame: NSRect) {
        super.init(frame: frame)
        addSubview(stage)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError("not from a nib") }
    override var isFlipped: Bool { true }
    override func setFrameSize(_ s: NSSize) {
        super.setFrameSize(s)
        stage.setFrameOrigin(NSPoint(x: (s.width - stage.frame.width) / 2, y: 0))
    }

    // ------------------------------------------------------------------ the pointer
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        let t = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(t); area = t
    }
    override func mouseEntered(with event: NSEvent) { controller?.pointerMoved() }
    override func mouseMoved(with event: NSEvent) { controller?.pointerMoved() }
    override func mouseExited(with event: NSEvent) { controller?.setHover(false) }

    // ------------------------------------------------------------------ files dropped in Laci
    // A drag that reaches the island opens it into a drop box; let go and the files are in Laci.
    private func files(_ info: NSDraggingInfo) -> [URL] {
        // the island's own files going out don't come back in
        guard info.draggingSource as? IslandDrag == nil else { return [] }
        return info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }
    override func draggingEntered(_ info: NSDraggingInfo) -> NSDragOperation { controller?.drop(over: files(info).count) == true ? .copy : [] }
    override func draggingUpdated(_ info: NSDraggingInfo) -> NSDragOperation { (controller?.dropping ?? 0) > 0 ? .copy : [] }
    override func draggingExited(_ info: NSDraggingInfo?) { _ = controller?.drop(over: 0) }
    override func draggingEnded(_ info: NSDraggingInfo) { if (controller?.dropping ?? 0) > 0 { _ = controller?.drop(over: 0) } }
    override func performDragOperation(_ info: NSDraggingInfo) -> Bool { controller?.dropped(files(info)) ?? false }
}

/// Files on their way out of the island. Kept by the controller: the row they came from is gone
/// long before they land.
final class IslandDrag: NSObject, NSDraggingSource {
    var ended: ((NSDragOperation) -> Void)?
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { context == .outsideApplication ? .copy : [] }
    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) { ended?(operation) }

    /// What hangs from the pointer: the file's icon and its name on a dark chip.
    static func image(_ url: URL, icon: NSImage) -> NSImage {
        let font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        let para = NSMutableParagraphStyle(); para.lineBreakMode = .byTruncatingMiddle
        let text = NSAttributedString(string: url.lastPathComponent, attributes: [.font: font, .foregroundColor: UI.nsText, .paragraphStyle: para])
        let w = min(230, ceil(text.size().width)), size = NSSize(width: w + 58, height: 44)
        return NSImage(size: size, flipped: true) { r in
            NSColor(white: 0.13, alpha: 0.96).setFill()
            NSBezierPath(roundedRect: r.insetBy(dx: 0.5, dy: 0.5), xRadius: 12, yRadius: 12).fill()
            icon.draw(in: NSRect(x: 8, y: 6, width: 32, height: 32), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            text.draw(with: NSRect(x: 46, y: 14, width: w, height: 18), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            return true
        }
    }
}

/// A menu row that runs a closure.
final class MenuItem: NSMenuItem {
    private let act: () -> Void
    init(_ title: String, on: Bool = false, icon: NSImage? = nil, key: String = "", _ act: @escaping () -> Void) {
        self.act = act
        super.init(title: title, action: #selector(fire), keyEquivalent: key)
        target = self
        state = on ? .on : .off
        if let icon { let i = icon.copy() as! NSImage; i.size = NSSize(width: 18, height: 18); image = i }
    }
    required init(coder: NSCoder) { fatalError("not from a nib") }
    @objc private func fire() { act() }
}
