import AppKit

// What may and may not be kept as macOS's own pointer. Nothing here talks to the window server.
func pointerTests() {
    func look(_ grey: UInt8) -> Pointer.Look { .init(size: .init(width: 2, height: 2), hot: .zero, images: [.init(w: 2, h: 2, bgra: Data([UInt8](repeating: grey, count: 12) + [40, 30, 20, 90]))]) }
    let system = look(10), ours = look(20), newer = look(30), updated = look(40)
    var k = Pointer.Kept()
    k.note("a", system); k.ours.insert(ours.print)
    check(k.originals["a"] == system, "macOS's pointer is kept")
    k.note("a", ours)
    check(k.originals["a"] == system, "ours is never kept as macOS's")
    k.ours.insert(newer.print); k.note("a", ours)
    check(k.originals["a"] == system, "nor an older drawing of ours")
    k.note("a", updated)
    check(k.originals["a"] == updated, "a new one of macOS replaces the old")
    let again = try? PropertyListDecoder().decode(Pointer.Kept.self, from: PropertyListEncoder().encode(k))
    check(again?.originals == k.originals && again?.ours == k.ours, "the file gives back every pixel")
    check(Pointer.image(system.images[0]).map(Pointer.pixels) == system.images[0], "pixels to picture and back")
}
