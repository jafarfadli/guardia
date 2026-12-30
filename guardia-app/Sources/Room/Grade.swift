import CoreGraphics
import Foundation
import simd

// room.json: where everything is in the drawing and how each time of day is lit. Written by
// scripts/render-room.mjs from wallpaper/src/room.js, so the pictures and the app agree.
struct Room: Decodable {
    struct Squares: Decodable { let x, y, step, size, months: CGFloat; let weeks: Int }
    struct Dial: Decodable { let from, to: Double }
    struct Bed: Decodable { let x, floor, half: CGFloat }
    struct Glow: Decodable { let at, spread: [Float] }
    struct Geometry: Decodable {
        let width, height, floor: CGFloat
        let board, github, cpu, ram, ping: [CGFloat]
        let squares: Squares, dial: Dial, bed: Bed, glow: Glow
    }
    struct Step: Decodable { let radius: Float; let colour: String }
    /// What comes through the window: shapes on the wall and the floor, and the two colours laid there.
    struct Sun: Decodable { let panes: [[[Float]]]; let soft, screen: [Float] }
    struct Mood: Decodable { let name, from, base: String; let steps: [Step]; let warm, cool, glow: Float; let sun: Sun? }
    struct Print: Decodable {
        let lift, shadowTint, highlightTint, glowColor, vignette, paperTint: String
        let splitStrength, warmth, contrast, greenMute, glowStrength, vignetteStrength, paperTintStrength, paperGrain, filmGrain: Float
    }
    let geometry: Geometry, moods: [Mood], inkSkip: Float, grade: Print

    static func load(_ url: URL) -> Room? { (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(Room.self, from: $0) } }

    /// The mood at an hour and minute: the last one that started, over midnight too.
    func mood(hour: Int, minute: Int) -> Mood {
        let now = String(format: "%02d:%02d", hour, minute)
        return moods.last { $0.from <= now } ?? moods[moods.count - 1]
    }
}

// The faded print of DESIGN.md, layer 3, on a picture the app draws itself: the light of the room
// at that place, then the same steps as wallpaper/src/grade.js. Tests/grade.json holds what
// grade.js makes of a few colours, and the tests compare. Only the glow is simpler (each pixel
// glows by itself, without the blur), so words on bright paper stay a little darker, as they should.
struct Grade {
    typealias V = SIMD3<Float>
    let mood: Room.Mood
    private let base: V, steps: [(r: Float, c: V)], bulbs: SIMD2<Float>, spread: SIMD2<Float>, size: SIMD2<Float>
    /// The window: every pane by its edges (the way in, and how far along it the edge is).
    private let panes: [[SIMD3<Float>]], soft: SIMD4<Float>, screen: SIMD4<Float>
    private let lift, shadow, high, glow, vig, paper, tone: V
    private let p: Room.Print, inkSkip: Float

    static func hex(_ h: String) -> V {
        let n = Int(h.dropFirst(), radix: 16) ?? 0
        return V(Float((n >> 16) & 255), Float((n >> 8) & 255), Float(n & 255)) / 255
    }

    init(_ room: Room, mood: Room.Mood) {
        self.mood = mood
        p = room.grade; inkSkip = room.inkSkip
        base = Grade.hex(mood.base)
        steps = mood.steps.map { ($0.radius, Grade.hex($0.colour)) }
        bulbs = SIMD2(room.geometry.glow.at[0], room.geometry.glow.at[1])
        spread = SIMD2(room.geometry.glow.spread[0], room.geometry.glow.spread[1])
        panes = (mood.sun?.panes ?? []).map { p in
            let mid = p.reduce(SIMD2<Float>(0, 0)) { $0 + SIMD2($1[0], $1[1]) } / Float(p.count)
            return p.indices.map { i in
                let a = SIMD2(p[i][0], p[i][1]), b = SIMD2(p[(i + 1) % p.count][0], p[(i + 1) % p.count][1])
                var n = simd_normalize(SIMD2(a.y - b.y, b.x - a.x))
                if simd_dot(mid - a, n) < 0 { n = -n }
                return SIMD3(n.x, n.y, simd_dot(a, n))
            }
        }
        let rgba = { (c: [Float]?) in c.map { SIMD4($0[0] / 255, $0[1] / 255, $0[2] / 255, $0[3]) } ?? SIMD4<Float>(repeating: 0) }
        soft = rgba(mood.sun?.soft); screen = rgba(mood.sun?.screen)
        size = SIMD2(Float(room.geometry.width), Float(room.geometry.height))
        lift = Grade.hex(p.lift); shadow = Grade.hex(p.shadowTint); glow = Grade.hex(p.glowColor); vig = Grade.hex(p.vignette); paper = Grade.hex(p.paperTint)
        high = simd_mix(Grade.hex(p.highlightTint), V(0.86, 0.87, 0.88), V(repeating: mood.cool))
        let w = p.warmth + mood.warm - mood.cool * 0.045
        tone = V(1 + w, 1 + w * 0.25, 1 - w * 1.3)
    }

    private static func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }

    /// The light at a place in the room; its edges are soft over a few points, as on the wall.
    @inline(__always) private func light(_ at: SIMD2<Float>) -> V {
        var c = base
        for s in steps {
            let d = simd_length((at - bulbs) / spread) - s.r
            if d < 11 { c = simd_mix(s.c, c, V(repeating: Grade.smooth(-11, 11, d))) }
        }
        return c
    }

    /// How much of a place the window lights: 1 inside a pane, with an edge one point wide.
    @inline(__always) private func sunlit(_ at: SIMD2<Float>) -> Float {
        var most: Float = 0
        for p in panes {
            var least: Float = 1
            for e in p {
                let d = at.x * e.x + at.y * e.y - e.z + 0.5
                if d <= 0 { least = 0; break }
                least = min(least, d)
            }
            most = max(most, least)
        }
        return most
    }

    /// The window's light on a colour, as a canvas mixes it: soft light, then screen.
    @inline(__always) private func sun(_ c: V, _ k: Float) -> V {
        let zero = V(repeating: 0), one = V(repeating: 1), b = simd_clamp(c, zero, one), s = V(soft.x, soft.y, soft.z), h = V(screen.x, screen.y, screen.z)
        let low: V = ((b * 16 - V(repeating: 12)) * b + V(repeating: 4)) * b, root: V = b.squareRoot()
        let d = V(b.x <= 0.25 ? low.x : root.x, b.y <= 0.25 ? low.y : root.y, b.z <= 0.25 ? low.z : root.z), t: V = s * 2 - one
        let dark: V = b + t * b * (one - b), bright: V = b + t * (d - b)
        let mixed = V(s.x <= 0.5 ? dark.x : bright.x, s.y <= 0.5 ? dark.y : bright.y, s.z <= 0.5 ? dark.z : bright.z)
        let once = simd_mix(b, mixed, V(repeating: soft.w * k))
        return simd_mix(once, once + h - once * h, V(repeating: screen.w * k))
    }

    /// One colour at a place (room points); `fib` and `fib2` are the paper there, 0.5 for none.
    @inline(__always) func colour(_ raw: V, at: SIMD2<Float>, fib: Float = 0.5, fib2: Float = 0.5) -> V {
        let lit = panes.isEmpty ? 0 : sunlit(at)
        var c: V = (lit > 0 ? sun(raw, lit) : raw) * light(at)
        let own = c, zero = V(repeating: 0), one = V(repeating: 1)
        let l = simd_dot(c, V(0.299, 0.587, 0.114))
        let ink: Float = 1 - Grade.smooth(0.05, 0.13, l)
        if ink > 0 {
            let dry: Float = ink * inkSkip * Grade.smooth(0.55, 0.85, (fib + fib2) * 0.6)
            c += V(0.10, 0.075, 0.05) * dry
        }
        let g: Float = c.y - max(c.x, c.z)
        if g > 0 { c = simd_mix(c, V(1.02, 1, 0.94) * l, V(repeating: p.greenMute * Grade.smooth(0, 0.10, g))) }
        // blue-grey into the shadows, warm orange into the lights (soft light)
        let t: V = simd_mix(shadow, high, V(repeating: Grade.smooth(0.16, 0.80, l)))
        let a: V = simd_clamp(c, zero, one), ta: V = t * a
        let dark: V = ta * 2 + a * a * (one - t * 2)
        let root: V = a.squareRoot()
        let bright: V = (a - ta) * 2 + root * (t * 2 - one)
        let soft = V(t.x < 0.5 ? dark.x : bright.x, t.y < 0.5 ? dark.y : bright.y, t.z < 0.5 ? dark.z : bright.z)
        c = simd_mix(c, soft, V(repeating: p.splitStrength))
        c *= tone
        let mid = V(repeating: 0.46)
        c = (c - mid) * p.contrast + mid
        let k: Float = Grade.smooth(0.78, 0.88, simd_dot(own, V(0.2126, 0.7152, 0.0722)))
        c += own * glow * (k * p.glowStrength * mood.glow)
        c = simd_mix(c, c * paper, V(repeating: p.paperTintStrength))
        let mottle: Float = (fib - 0.5) * 1.6 + (fib2 - 0.5) * 0.6
        c *= 1 + mottle * p.paperGrain
        c = lift + (one - lift) * simd_clamp(c, zero, V(repeating: 1.2))
        var q: SIMD2<Float> = at / size - SIMD2(0.5, 0.5)
        q.x *= size.x / size.y
        c = simd_mix(c, vig, V(repeating: Grade.smooth(0.42, 1, simd_length(q) * 1.18) * p.vignetteStrength))
        return simd_clamp(c, zero, one)
    }

    // ------------------------------------------------------------------ the paper's own grain
    // A tile of 512 pixels that repeats without a seam: soft mottling and fine fibres.
    private static let side = 512
    private static let tile: (fib: [Float], fib2: [Float]) = {
        func hash(_ x: Int, _ y: Int, _ s: Int) -> Float {
            var h = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263 &+ s &* 1442695041)
            h = (h ^ (h >> 13)) &* 1274126177
            return Float((h ^ (h >> 16)) & 0xFFFF) / 65535
        }
        func noise(_ x: Float, _ y: Float, period: Int, seed: Int) -> Float {
            let i = Int(x), j = Int(y), u = smooth(0, 1, x - Float(i)), v = smooth(0, 1, y - Float(j)), i1 = (i + 1) % period, j1 = (j + 1) % period
            let a = hash(i, j, seed), b = hash(i1, j, seed), c = hash(i, j1, seed), d = hash(i1, j1, seed)
            return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
        }
        var fib = [Float](repeating: 0, count: side * side), fib2 = fib
        for y in 0..<side { for x in 0..<side {
            let u = Float(x) / Float(side), v = Float(y) / Float(side)
            var s: Float = 0, a: Float = 0.5, n = 8
            for o in 0..<5 { s += a * noise(u * Float(n), v * Float(n), period: n, seed: o); a *= 0.5; n *= 2 }
            fib[y * side + x] = s
            fib2[y * side + x] = noise(u * 180, v * 180, period: 180, seed: 9)
        } }
        return (fib, fib2)
    }()

    /// Prints a finished drawing: `origin` is where its top left corner is in the room, `scale` its
    /// pixels per room point.
    /// With `still`, everything is lit as at that one place (the cats).
    func apply(to ctx: CGContext, origin: CGPoint, scale: CGFloat, still: CGPoint? = nil) {
        guard let data = ctx.data else { return }
        ctx.flush()
        let w = ctx.width, h = ctx.height, row = ctx.bytesPerRow, buf = data.assumingMemoryBound(to: UInt8.self)
        let fixed = still.map { SIMD2(Float($0.x), Float($0.y)) }
        let k = Float(1 / scale), x0 = Float(origin.x), y0 = Float(origin.y), side = Grade.side, film = p.filmGrain
        Grade.tile.fib.withUnsafeBufferPointer { fib in Grade.tile.fib2.withUnsafeBufferPointer { fib2 in
            nonisolated(unsafe) let buf = buf, fib = fib, fib2 = fib2
            DispatchQueue.concurrentPerform(iterations: (h + 31) / 32) { band in
                for y in (band * 32)..<min(h, band * 32 + 32) {
                    let line = buf + y * row, ry = y0 + Float(y) * k, py = (Int(ry * 2) % side + side) % side
                    for x in 0..<w {
                        let o = line + x * 4, a = o[3]
                        if a == 0 { continue }
                        let alpha = Float(a) / 255, rx = x0 + Float(x) * k, px = (Int(rx * 2) % side + side) % side
                        let at = SIMD2(rx, ry), f = fib[py * side + px], f2 = fib2[py * side + px]
                        let raw: V = V(Float(o[0]), Float(o[1]), Float(o[2])) / (255 * alpha)
                        var c: V = colour(raw, at: fixed ?? at, fib: f, fib2: f2)
                        // film grain, in cells of two pixels
                        var n = UInt32(truncatingIfNeeded: (Int(rx) &* 374761393) &+ (Int(ry) &* 668265263))
                        n = (n ^ (n >> 13)) &* 1274126177
                        let l = simd_dot(c, V(0.299, 0.587, 0.114)), grain = Float((n ^ (n >> 16)) & 0xFFFF) / 65535 - 0.5
                        let speck: Float = grain * film * (0.55 + 1.8 * l * (1 - l))
                        c = simd_clamp(c + V(repeating: speck), V(repeating: 0), V(repeating: 1)) * (alpha * 255) + V(repeating: 0.5)
                        o[0] = UInt8(min(Float(a), c.x)); o[1] = UInt8(min(Float(a), c.y)); o[2] = UInt8(min(Float(a), c.z))
                    }
                }
            }
        } }
    }

    /// Which light a place is in: the step round the bulbs, from the darkest, and in the window's light or not.
    func step(at p: CGPoint) -> Int {
        let at = SIMD2(Float(p.x), Float(p.y)), d = simd_length((at - bulbs) / spread)
        return steps.filter { d < $0.r }.count * 2 + (sunlit(at) > 0.5 ? 1 : 0)
    }

    /// A finished picture as it looks at one place in the room, `size` pixels large.
    func tint(_ img: CGImage, at p: CGPoint, size: CGSize) -> CGImage? {
        let w = Int(size.width.rounded()), h = Int(size.height.rounded())
        guard w > 0, h > 0, let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        apply(to: ctx, origin: .zero, scale: 2, still: p)
        return ctx.makeImage()
    }

    /// Draws in room points, down from the top left, and prints it: `frame` is its place in the room.
    func picture(_ frame: CGRect, scale: CGFloat, _ draw: (CGContext) -> Void) -> CGImage? {
        let w = Int((frame.width * scale).rounded(.up)), h = Int((frame.height * scale).rounded(.up))
        guard w > 0, h > 0, let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: scale, y: -scale)
        ctx.translateBy(x: -frame.minX, y: -frame.minY)
        draw(ctx)
        apply(to: ctx, origin: frame.origin, scale: scale)
        return ctx.makeImage()
    }
}
