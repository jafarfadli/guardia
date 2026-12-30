import AppKit
import CryptoKit

// The pointers of Maestro: arrow, paw for links, text beam, open and closed paw, a ball of wool while
// an app is busy (drawn in cursor/cursors.js). macOS has no public way to change them, so this asks
// the window server directly. It holds until logout; Guardia does it again at every start.
//
// Taking them away needs both halves: CoreCursorUnregisterAll brings back the numbered ones, but not
// the arrow and the beam. Those are copied to a file first, and never from a pointer of our own.
enum Pointer {
    struct Look: Codable, Equatable {
        struct Image: Codable, Equatable { var w: Int, h: Int, bgra: Data }
        var size: CGSize, hot: CGPoint
        var frames = 1, duration = 0.0
        var images: [Image]
        var print: String { images.map { SHA256.hash(data: $0.bgra).map { String(format: "%02x", $0) }.joined() }.joined(separator: " ") }
    }
    /// What macOS had, and the prints of everything that was ever put in its place.
    struct Kept: Codable {
        var originals: [String: Look] = [:]
        var ours: Set<String> = []
        /// `now` is what is registered before a change: keep it, unless it is ours.
        mutating func note(_ name: String, _ now: Look) { if !ours.contains(now.print) { originals[name] = now } }
    }
    private struct Art { let file: String, names: [String], size: CGSize, hot: CGPoint, frames: Int, scales: [Int] }
    private static let arts = [
        Art(file: "arrow", names: ["com.apple.coregraphics.Arrow", "com.apple.coregraphics.ArrowS"], size: .init(width: 28, height: 40), hot: .init(x: 5, y: 5), frames: 1, scales: [1, 2, 5, 10]),
        Art(file: "text", names: ["com.apple.coregraphics.IBeam", "com.apple.coregraphics.IBeamS"], size: .init(width: 23, height: 22), hot: .init(x: 12, y: 11), frames: 1, scales: [1, 2, 5, 10]),
        Art(file: "link", names: ["com.apple.cursor.13"], size: .init(width: 32, height: 32), hot: .init(x: 6, y: 5), frames: 1, scales: [1, 2, 5, 10]),
        Art(file: "open", names: ["com.apple.cursor.12"], size: .init(width: 32, height: 32), hot: .init(x: 16, y: 17), frames: 1, scales: [1, 2, 5, 10]),
        Art(file: "shut", names: ["com.apple.cursor.11"], size: .init(width: 32, height: 32), hot: .init(x: 16, y: 17), frames: 1, scales: [1, 2, 5, 10]),
        Art(file: "busy", names: ["com.apple.cursor.4"], size: .init(width: 28, height: 40), hot: .init(x: 5, y: 5), frames: 15, scales: [1, 2]),
    ]
    /// CoreCursorUnregisterAll leaves these as they are.
    private static let kept = arts.prefix(2).flatMap(\.names)
    private static let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".guardia/kursor-asli.plist")
    private(set) static var problem = ""

    /// Safe to call again: does nothing while ours are in place.
    @discardableResult static func put() -> Bool {
        problem = ""
        guard let server else { return fail("fungsi macOS tidak ada") }
        if !prints.isEmpty, inPlace == arts.flatMap(\.names).count { return true }
        guard var k = load() else { return fail("cadangan rusak") }
        var looks: [Look] = []
        for a in arts {
            let images = a.scales.compactMap { s in (try? Data(contentsOf: art(a.file, s))).flatMap { NSBitmapImageRep(data: $0)?.cgImage } }
            guard images.count == a.scales.count else { return fail("gambar \(a.file) tidak ada") }
            looks.append(Look(size: a.size, hot: a.hot, frames: a.frames, duration: a.frames > 1 ? 0.06 : 0, images: images.map(pixels)))
        }
        for name in kept {
            guard let now = server.read(name), !now.images.isEmpty else { return fail("kursor asli tidak terbaca") }
            k.note(name, now)
            guard k.originals[name] != nil else { return fail("kursor asli tidak diketahui") }
        }
        // on disk before anything changes: a crash half way must not make ours look like macOS's
        k.ours.formUnion(looks.map(\.print))
        guard save(k) else { return fail("cadangan tidak tersimpan") }
        for (a, look) in zip(arts, looks) {
            prints[a.file] = look.print
            for name in a.names where !server.write(name, look) { takeAway(); return fail("macOS menolak \(a.file)") }
        }
        guard inPlace == arts.flatMap(\.names).count else { takeAway(); return fail("macOS tidak menyimpan gambarnya") }
        return true
    }
    private static var prints: [String: String] = [:]
    private static var inPlace: Int { arts.reduce(0) { n, a in n + a.names.filter { server?.read($0)?.print == prints[a.file] }.count } }

    /// macOS's own again.
    @discardableResult static func takeAway() -> Bool {
        guard let server, let k = load() else { return false }
        prints = [:]
        server.forget()
        var ok = !k.originals.isEmpty
        for name in kept { if let l = k.originals[name] { ok = server.write(name, l) && ok } }
        return ok
    }

    static var debugState: [String: Any] {
        return ["ours": prints.isEmpty ? 0 : inPlace, "of": arts.flatMap(\.names).count, "problem": problem]
    }

    private static func fail(_ s: String) -> Bool { problem = s; return false }
    private static func art(_ n: String, _ s: Int) -> URL { Bundle.main.resourceURL!.appendingPathComponent("cursor/\(n)@\(s)x.png") }
    /// nil: there is a file, but it can't be read. It is then left alone.
    private static func load() -> Kept? {
        guard FileManager.default.fileExists(atPath: file.path) else { return Kept() }
        return (try? Data(contentsOf: file)).flatMap { try? PropertyListDecoder().decode(Kept.self, from: $0) }
    }
    private static func save(_ k: Kept) -> Bool {
        let e = PropertyListEncoder(); e.outputFormat = .binary
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        return (try? e.encode(k).write(to: file, options: .atomic)) != nil
    }

    // ------------------------------------------------------------ pixels
    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    private static let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
    static func pixels(_ i: CGImage) -> Look.Image {
        var d = Data(count: i.width * i.height * 4)
        d.withUnsafeMutableBytes { p in
            CGContext(data: p.baseAddress, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: space, bitmapInfo: info)?
                .draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
        }
        return .init(w: i.width, h: i.height, bgra: d)
    }
    static func image(_ i: Look.Image) -> CGImage? {
        CGDataProvider(data: i.bgra as CFData).flatMap {
            CGImage(width: i.w, height: i.h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: i.w * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: info),
                    provider: $0, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        }
    }

    // ------------------------------------------------------------ the window server
    private static let server = Server()
    private struct Server {
        typealias Main = @convention(c) () -> Int32
        typealias Forget = @convention(c) (Int32) -> Int32
        typealias Copy = @convention(c) (Int32, UnsafePointer<CChar>, UnsafeMutablePointer<CGSize>, UnsafeMutablePointer<CGPoint>, UnsafeMutablePointer<UInt>, UnsafeMutablePointer<CGFloat>, UnsafeMutablePointer<Unmanaged<CFArray>?>) -> Int32
        typealias Register = @convention(c) (Int32, UnsafePointer<CChar>, Bool, Bool, CGSize, CGPoint, UInt, CGFloat, CFArray, UnsafeMutablePointer<Int32>) -> Int32
        let id: Int32, copy: Copy, register: Register, forgetAll: Forget

        init?() {
            let libs = ["/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",
                        "/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices",
                        "/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics"].compactMap { (p: String) in dlopen(p, RTLD_LAZY) }
            func find(_ n: String) -> UnsafeMutableRawPointer? { libs.lazy.compactMap { dlsym($0, n) }.first }
            guard let m = find("CGSMainConnectionID"), let c = find("CGSCopyRegisteredCursorImages"), let r = find("CGSRegisterCursorWithImages"), let f = find("CoreCursorUnregisterAll") else { return nil }
            id = unsafeBitCast(m, to: Main.self)()
            copy = unsafeBitCast(c, to: Copy.self); register = unsafeBitCast(r, to: Register.self); forgetAll = unsafeBitCast(f, to: Forget.self)
        }
        func read(_ name: String) -> Look? {
            var size = CGSize.zero, hot = CGPoint.zero, frames: UInt = 0, duration: CGFloat = 0, list: Unmanaged<CFArray>?
            guard copy(id, name, &size, &hot, &frames, &duration, &list) == 0, let list else { return nil }
            let images = (list.takeRetainedValue() as NSArray).map { Pointer.pixels($0 as! CGImage) }
            return Look(size: size, hot: hot, frames: Int(frames), duration: Double(duration), images: images)
        }
        func write(_ name: String, _ l: Look) -> Bool {
            var seed: Int32 = 0
            let images = l.images.compactMap(Pointer.image)
            return images.count == l.images.count && register(id, name, true, true, l.size, l.hot, UInt(l.frames), l.duration, images as CFArray, &seed) == 0
        }
        func forget() { _ = forgetAll(id) }
    }
}
