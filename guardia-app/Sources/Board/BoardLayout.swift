import CoreGraphics
import Foundation

// Where the stickies go, in the room's own points (1440 × 900, down from the top left): in three or
// four columns, each as tall as its words need, one under the other, and cut when a column is full.
// What doesn't fit is counted, never squeezed.
enum BoardLayout {
    struct Place: Equatable {
        let id: String
        var frame: CGRect
        var angle: CGFloat = 0      // a little askew, the way they were stuck on
    }
    struct Plan: Equatable {
        var places: [Place] = []
        var more = 0
        subscript(id: String) -> Place? { places.first { $0.id == id } }
    }
    static let area = CGRect(x: 98, y: 110, width: 786, height: 494)
    static let gap: CGFloat = 22, least: CGFloat = 58

    static func columns(_ n: Int) -> Int { n <= 6 ? 3 : 4 }
    static func width(_ n: Int) -> CGFloat { let c = CGFloat(columns(n)); return ((area.width - gap * (c - 1)) / c).rounded(.down) }

    /// `height` is what a sticky needs at a width.
    static func plan(_ ids: [String], height: (String, CGFloat) -> CGFloat) -> Plan {
        var plan = Plan()
        // each into the column that ends highest
        let cols = columns(ids.count), w = width(ids.count), fits = Int((area.height + gap) / (least + gap))
        let shown = ids.prefix(cols * fits)
        plan.more = ids.count - shown.count
        var stacks = Array(repeating: [(id: String, h: CGFloat)](), count: cols)
        for id in shown {
            let need = min(area.height, max(least, height(id, w)))
            let c = stacks.indices.filter { stacks[$0].count < fits }.min { sum(stacks[$0]) < sum(stacks[$1]) } ?? 0
            stacks[c].append((id, need))
        }
        for (c, stack) in stacks.enumerated() {
            let room = area.height - gap * CGFloat(max(0, stack.count - 1)), most = cap(stack.map(\.h), into: room)
            var y = area.minY
            for s in stack {
                let h = min(s.h, most).rounded(.down)
                let drop = stack.count == 1 ? shift(s.id) : 0
                plan.places.append(Place(id: s.id, frame: CGRect(x: area.minX + CGFloat(c) * (w + gap), y: y + min(drop, area.height - h), width: w, height: h), angle: tilt(s.id)))
                y += h + gap
            }
        }
        plan.places.sort { a, b in ids.firstIndex(of: a.id)! < ids.firstIndex(of: b.id)! }
        return plan
    }

    private static func sum(_ s: [(id: String, h: CGFloat)]) -> CGFloat { s.reduce(0) { $0 + $1.h + gap } }

    /// The height at which these, cut to it, fill `room`: the short ones keep theirs.
    static func cap(_ hs: [CGFloat], into room: CGFloat) -> CGFloat {
        guard hs.reduce(0, +) > room else { return .greatestFiniteMagnitude }
        var left = room, sorted = hs.sorted()
        while let h = sorted.first, h * CGFloat(sorted.count) <= left { left -= h; sorted.removeFirst() }
        return sorted.isEmpty ? .greatestFiniteMagnitude : left / CGFloat(sorted.count)
    }

    /// The place a dragged sticky would take: the one nearest to its middle.
    static func slot(_ p: CGPoint, in places: [Place]) -> Int? {
        let far = places.map { hypot($0.frame.midX - p.x, $0.frame.midY - p.y) }
        return far.indices.min { far[$0] < far[$1] }
    }

    // the same for the same sticky, always
    private static func hash(_ id: String, _ salt: UInt64) -> CGFloat {
        var h: UInt64 = 1469598103934665603 ^ salt
        for b in id.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        h ^= h >> 29; h = h &* 0x9E3779B97F4A7C15; h ^= h >> 32
        return CGFloat(h % 1000) / 1000
    }
    static func tilt(_ id: String) -> CGFloat { let t = hash(id, 1) * 2 - 1; return (t < 0 ? -0.006 : 0.006) + t * 0.008 }
    static func shift(_ id: String) -> CGFloat { (hash(id, 2) * 9).rounded() }
}
