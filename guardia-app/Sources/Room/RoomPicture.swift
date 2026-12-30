import AppKit

// What changes on the wall: the GitHub squares, the two needles, the ping. Drawn in room points with
// the same ink and printed through the same grade as the picture under them (wallpaper/src/room.js
// draws the frames, the dials and the words that never change).
struct RoomPicture {
    enum Part: CaseIterable { case github, cpu, ram, ping }
    let room: Room, grade: Grade
    private var g: Room.Geometry { room.geometry }

    struct GitHub: Equatable { var weeks: [[Int]] = [], months: [String] = [], streak = 0 }     // level per day, -1 for a day still to come
    struct Load: Equatable { var cpu = 0.0, ram = 0.0, pressure = 0.0 }                          // cpu and pressure 0…1, ram in GB
    enum Line: String { case waiting = "menunggu", fast = "lancar", slow = "lambat", down = "putus" }
    struct Ping: Equatable { var history: [Double?] = [], line = Line.waiting }

    /// Where a part is in the room.
    func frame(_ p: Part) -> CGRect {
        func r(_ a: [CGFloat]) -> CGRect { CGRect(x: a[0], y: a[1], width: a[2], height: a[3]) }
        switch p {
        case .github: return r(g.github)
        case .ping: return r(g.ping)
        case .cpu: return CGRect(x: g.cpu[0] - g.cpu[2], y: g.cpu[1] - g.cpu[2], width: g.cpu[2] * 2, height: g.cpu[2] * 2)
        case .ram: return CGRect(x: g.ram[0] - g.ram[2], y: g.ram[1] - g.ram[2], width: g.ram[2] * 2, height: g.ram[2] * 2)
        }
    }

    private static let levels = ["#E2D6B8", "#BCCB92", "#8FB07A", "#5F9066", "#37694C"].map { NSColor(hex: $0) }

    func github(_ d: GitHub?, scale: CGFloat) -> CGImage? {
        let f = frame(.github), q = g.squares
        return grade.picture(f, scale: scale) { ctx in
            guard let d else {
                StickyPaper.words("belum ada data", at: CGPoint(x: f.midX, y: f.midY + 6), size: 15, color: NSColor(hex: "#7A604A"), side: .middle, in: ctx)
                StickyPaper.words("masuk dulu dengan gh auth login", at: CGPoint(x: f.midX, y: f.midY + 27), size: 12.5, color: NSColor(hex: "#7A604A"), side: .middle, in: ctx)
                return
            }
            if d.streak > 0 { StickyPaper.words("\(d.streak) hari beruntun", at: CGPoint(x: f.maxX - 20, y: f.minY + 37), size: 14.5, color: NSColor(hex: "#4D7A4F"), side: .right, in: ctx) }
            for (i, m) in d.months.enumerated() where !m.isEmpty { StickyPaper.words(m, at: CGPoint(x: q.x + CGFloat(i) * q.step, y: q.months), size: 12, color: NSColor(hex: "#7A604A"), in: ctx) }
            var today: CGRect?
            for (i, w) in d.weeks.enumerated() { for (j, lv) in w.enumerated() where lv >= 0 {
                let r = CGRect(x: q.x + CGFloat(i) * q.step, y: q.y + CGFloat(j) * q.step, width: q.size, height: q.size)
                ctx.setFillColor(RoomPicture.levels[min(lv, 4)].cgColor); ctx.fill(r)
                if lv > 0 { Ink.box(r, width: 0.9, color: NoteLook.ink.withAlphaComponent(0.65), seed: i * 9 + j, over: 0.4, in: ctx) }
                today = r
            } }
            if let t = today { Ink.stroke(Ink.ellipse(t.insetBy(dx: -4.8, dy: -4.8), from: 0.3, to: 6.5), width: 1.9, color: Theme.mutedRed, seed: 5, in: ctx) }
        }
    }

    /// A needle and the number under it; `v` is 0…1 along the dial.
    func dial(_ p: Part, _ v: Double, _ big: String, scale: CGFloat) -> CGImage? {
        let f = frame(p), c = CGPoint(x: f.midX, y: f.midY), r = f.width / 2
        return grade.picture(f, scale: scale) { ctx in
            StickyPaper.words(big, at: CGPoint(x: c.x, y: c.y + r * 0.66), size: big.count > 4 ? 18 : 21, weight: .heavy, side: .middle, in: ctx)
            let a = (g.dial.from + (g.dial.to - g.dial.from) * min(1, max(0, v))) * .pi
            Ink.stroke([CGPoint(x: c.x - cos(a) * 9, y: c.y - sin(a) * 9), CGPoint(x: c.x + cos(a) * (r - 17), y: c.y + sin(a) * (r - 17))], width: 3.4, color: NSColor(hex: "#9C3527"), seed: 3, taper: 0.7, wobble: 0.1, in: ctx)
            ctx.setFillColor(NoteLook.ink.cgColor); ctx.fillEllipse(in: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10))
        }
    }

    func ping(_ d: Ping, scale: CGFloat) -> CGImage? {
        let f = frame(.ping), lit = NSColor(hex: d.line == .down ? "#E08A6E" : d.line == .slow ? "#E3B456" : "#A9D58B"), dim = NSColor(hex: "#9DB59A")
        return grade.picture(f, scale: scale) { ctx in
            let now = d.history.last.flatMap { $0 }
            let big = d.line == .down || now == nil ? "–" : String(Int(now!.rounded()))
            let w = StickyPaper.words(big, at: CGPoint(x: f.minX + 13, y: f.minY + 67), size: 40, weight: .heavy, color: lit, in: ctx)
            StickyPaper.words("ms", at: CGPoint(x: f.minX + 18 + w, y: f.minY + 67), size: 16, color: lit, in: ctx)
            StickyPaper.words(d.line.rawValue, at: CGPoint(x: f.minX + 14, y: f.minY + 87), size: 14, color: d.line == .down ? lit : dim, in: ctx)
            // the newest answer is on the right; no bar means no answer
            for (k, ms) in d.history.suffix(20).enumerated() {
                let x = f.minX + 116 + CGFloat(20 - min(20, d.history.count) + k) * 7.6, base = f.minY + 84
                guard let ms else { ctx.setFillColor(NSColor(hex: "#C4604C").cgColor); ctx.fill(CGRect(x: x, y: base - 3, width: 5.2, height: 3)); continue }
                let h = 6 + min(1, sqrt(ms / 200)) * 58
                ctx.setFillColor(NSColor(hex: ms > NetPing.slow ? "#E3B456" : "#8FC077").cgColor)
                ctx.fill(CGRect(x: x, y: base - h, width: 5.2, height: h))
            }
        }
    }
}

/// How the room lies on a screen: as large as it has to be to fill it, from the middle.
struct RoomFit: Equatable {
    let k: CGFloat, dx: CGFloat, dy: CGFloat, screen: CGSize
    init(_ s: CGSize, _ g: Room.Geometry) {
        k = max(s.width / g.width, s.height / g.height)
        dx = (s.width - g.width * k) / 2; dy = (s.height - g.height * k) / 2; screen = s
    }
    /// From the room (down from its top left) to the screen (down from its top left), and back.
    func onScreen(_ r: CGRect) -> CGRect { CGRect(x: r.minX * k + dx, y: r.minY * k + dy, width: r.width * k, height: r.height * k) }
    func inRoom(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - dx) / k, y: (p.y - dy) / k) }
}
