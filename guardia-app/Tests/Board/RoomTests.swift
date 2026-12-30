import CoreGraphics
import Foundation
import simd

func gradeTests() {
    let here = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
    guard let room = Room.load(here.appendingPathComponent("Resources/room/room.json")) else { check(false, "room.json reads"); return }
    struct Patch: Decodable { let x, y: Float; let from: String; let to: [Float] }
    guard let d = try? Data(contentsOf: here.appendingPathComponent("Tests/grade.json")), let all = try? JSONDecoder().decode([String: [Patch]].self, from: d) else { check(false, "grade.json reads"); return }
    equal(room.moods.map(\.name), ["pagi", "siang", "sore", "malam"], "four moods, in the order of the day")
    for m in room.moods {
        let g = Grade(room, mood: m), list = all[m.name] ?? []
        var sum: Float = 0, worst: Float = 0
        // a patch that an edge of the window's light runs through is an average of two colours
        let whole = { (p: Patch) in Set([(-14, -14), (14, -14), (-14, 14), (14, 14), (0, 0)].map { g.step(at: CGPoint(x: CGFloat(p.x) + $0.0, y: CGFloat(p.y) + $0.1)) % 2 }).count == 1 }
        let flat = list.filter(whole)
        for p in flat {
            let c = g.colour(Grade.hex(p.from), at: SIMD2(p.x, p.y)) * 255
            for k in 0..<3 { let off: Float = (c[k] - p.to[k]).magnitude; sum += off; worst = max(worst, off) }
        }
        let mean = sum / Float(max(1, flat.count * 3))
        print("   \(m.name): off by \(String(format: "%.1f", mean)) of 255, \(String(format: "%.0f", worst)) at most")
        check(flat.count > 60 && flat.contains { g.step(at: CGPoint(x: CGFloat($0.x), y: CGFloat($0.y))) % 2 == 1 } && mean < 3 && worst < 20, "\(m.name) looks the same as grade.js makes it")
    }
    let times: [[Int]] = [[4, 59], [5, 0], [9, 59], [10, 0], [15, 0], [18, 0], [23, 30], [0, 0]]
    let found: [String] = times.map { room.mood(hour: $0[0], minute: $0[1]).name }
    equal(found, ["malam", "pagi", "pagi", "siang", "sore", "malam", "malam", "malam"], "which mood when")

    let g = Grade(room, mood: room.moods[2]), t0 = Date()
    let img = g.picture(CGRect(x: 100, y: 100, width: 300, height: 300), scale: 2) { $0.setFillColor(CGColor(srgbRed: 0.95, green: 0.84, blue: 0.49, alpha: 1)); $0.fill(CGRect(x: 110, y: 110, width: 280, height: 280)) }
    let ms = Date().timeIntervalSince(t0) * 1000
    check(img?.width == 600 && img?.height == 600, "a sticky's picture")
    print("   a sticky printed in \(String(format: "%.0f", ms)) ms")
}
