import AppKit
import ImageIO
import UniformTypeIdentifiers

// The photos that hang on the board. A chosen picture is turned upright, scaled down and faded a
// little toward the room's cream: a print in an old room rather than a screen. The copies are kept in
// ~/.guardia/photos; the pictures themselves are never touched.
final class Photos {
    static let count = 3
    static let home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".guardia/photos")
    struct Slot: Codable, Equatable { var name: String; var file: String }

    var onChange: (() -> Void)?
    private(set) var slots: [Slot?] = Array(repeating: nil, count: Photos.count)
    private let dir: URL
    private var index: URL { dir.appendingPathComponent("photos.json") }
    private var cache: [String: CGImage] = [:]

    init(dir: URL = Photos.home) {
        self.dir = dir
        guard let d = try? Data(contentsOf: index), let s = try? JSONDecoder().decode([Slot?].self, from: d) else { return }
        // the shelves of the 3D room had five frames: the first ones that are filled move here
        for (i, v) in s.compactMap({ $0 }).filter({ FileManager.default.fileExists(atPath: dir.appendingPathComponent($0.file).path) }).prefix(Photos.count).enumerated() where s.count > Photos.count { slots[i] = v }
        if s.count <= Photos.count { for (i, v) in s.enumerated() { slots[i] = v } }
    }

    func image(_ i: Int) -> CGImage? {
        guard slots.indices.contains(i), let s = slots[i] else { return nil }
        if let c = cache[s.file] { return c }
        guard let src = CGImageSourceCreateWithURL(dir.appendingPathComponent(s.file) as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        cache[s.file] = img
        return img
    }

    /// Ask for a picture (the open panel needs Guardia in front for a moment).
    func choose(_ i: Int) {
        let panel = NSOpenPanel()
        panel.message = "Pilih foto untuk digantung di papan"
        panel.prompt = "Pasang"
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        NSApp.activate()
        panel.begin { [weak self] answer in if answer == .OK, let url = panel.url { self?.set(i, from: url) } }
    }

    /// The first empty place, or the first of all.
    var free: Int { slots.firstIndex { $0 == nil } ?? 0 }

    @discardableResult
    func set(_ i: Int, from url: URL) -> Bool {
        guard slots.indices.contains(i), let jpeg = Photos.print(url) else { return false }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = "foto\(i + 1)-\(Int(Date().timeIntervalSince1970 * 1000)).jpg"
        guard (try? jpeg.write(to: dir.appendingPathComponent(file))) != nil else { return false }
        bin(slots[i])
        slots[i] = Slot(name: url.lastPathComponent, file: file)
        save()
        return true
    }

    func clear(_ i: Int) {
        guard slots.indices.contains(i), slots[i] != nil else { return }
        bin(slots[i])
        slots[i] = nil
        save()
    }

    /// The old copy goes to the Trash: it may be the only one left.
    private func bin(_ s: Slot?) {
        guard let s else { return }
        cache[s.file] = nil
        try? FileManager.default.trashItem(at: dir.appendingPathComponent(s.file), resultingItemURL: nil)
    }

    private func save() {
        if let d = try? JSONEncoder().encode(slots) { try? d.write(to: index, options: .atomic) }
        onChange?()
    }

    /// Upright, at most 640 px across, a touch less colour and a little cream: a JPEG.
    static func print(_ url: URL) -> Data? {
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 640]
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary),
              let ctx = CGContext(data: nil, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let raw = ctx.data else { return nil }
        // a picture with holes in it lies on white paper
        let r = CGRect(x: 0, y: 0, width: img.width, height: img.height)
        ctx.setFillColor(.white); ctx.fill(r); ctx.draw(img, in: r)
        let px = raw.bindMemory(to: UInt8.self, capacity: img.width * img.height * 4), cream: [Float] = [226, 209, 174]
        for i in 0..<(img.width * img.height) {
            let o = i * 4, l = 0.299 * Float(px[o]) + 0.587 * Float(px[o + 1]) + 0.114 * Float(px[o + 2])
            for k in 0..<3 { let v = Float(px[o + k]), grey = v + (l - v) * 0.15; px[o + k] = UInt8(max(0, min(255, grey + (cream[k] - grey) * 0.1))) }
        }
        let data = NSMutableData()
        guard let out = ctx.makeImage(), let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, out, [kCGImageDestinationLossyCompressionQuality: 0.86] as CFDictionary)
        return CGImageDestinationFinalize(dest) ? data as Data : nil
    }
}
