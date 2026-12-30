import AppKit

// Maestro and Maestra together. What goes on around them (music, an empty battery, a hot Mac,
// Claude at work) reaches both; an alarm and the charger too. Every few seconds, when both can be
// seen with nothing to do, they may play: a chase, one grooming the other, him swatting her tail
// while she naps in her bed (she jumps, then chases him).
final class Household {
    let maestro: PetController
    let maestra: PetController
    var mood = PetController.Mood() { didSet { maestro.mood = mood; maestra.mood = mood } }
    private var timer: Timer?
    private var quietUntil = Date().addingTimeInterval(45)
    private(set) var lastPlay = "-"

    init(maestro: PetController, maestra: PetController) {
        self.maestro = maestro
        self.maestra = maestra
    }

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in self?.tick() }
        timer?.tolerance = 1
    }

    private func other(_ c: PetController) -> PetController { c === maestro ? maestra : maestro }
    private var both: Bool { maestro.visible && maestra.visible }

    // ------------------------------------------------------------------ what happens to both
    /// Claude handed the turn back: Maestro says so (Maestra when he's off).
    func handBack(_ name: String) { (maestro.visible ? maestro : maestra).handBack(name) }

    func alert(dismiss: @escaping () -> Void) { maestro.alert(dismiss: dismiss); maestra.alert(dismiss: dismiss) }
    func alertEnd() { maestro.alertEnd(); maestra.alertEnd() }
    func plugged() {
        maestro.plugged()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.maestra.plugged() }
    }

    // ------------------------------------------------------------------ playing together
    private func tick() {
        guard both, Date() > quietUntil else { return }
        let r = Double.random(in: 0...1)
        let calm = mood.lowBattery || mood.hot
        if maestra.asleep && maestra.napping && maestro.free && r < 0.12 { swatTail() }
        else if maestro.free && maestra.free {
            if !calm && r < 0.07 { chase() } else if r < 0.13 { groom() }
        }
    }

    /// One runs off; the other runs after and swats on arriving.
    func chase(runner: PetController? = nil) {
        let a = runner ?? (Bool.random() ? maestro : maestra), b = other(a)
        let mid = (NSScreen.screens.first?.frame.midX ?? 720) - a.size.width / 2
        let dir: CGFloat = a.x < mid ? 1 : -1
        let goal = a.go(to: a.x + dir * CGFloat.random(in: 380...620), speed: 2.6)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak b] in
            guard let b else { return }
            b.go(to: goal - dir * b.size.width * 0.75, speed: 2.6) { [weak b] in b?.act(.swipe, for: 0.5, facing: dir) }
        }
        played("chase")
    }

    /// One walks up to the other and licks its head; the other purrs.
    func groom() {
        let g = Bool.random() ? maestro : maestra, o = other(g)
        // the one being groomed stays put
        o.act(.idle, for: 30)
        let side: CGFloat = g.x < o.x ? -1 : 1
        g.go(to: o.x + side * g.size.width * 0.42) { [weak g, weak o] in
            guard let g, let o, o.state == .idle else { return }
            g.act(.groom, for: 6, facing: -side)
            o.act(.purr, for: 6, facing: side)
        }
        played("groom")
    }

    /// She naps; he sneaks up behind her and swats her tail three times. She jumps, then chases him.
    func swatTail() {
        let f = maestra.facing
        // her rear is behind her; his swipe lands about 0.79 of his width ahead of him
        let rear = maestra.x + (f > 0 ? 0.28 : 0.72) * maestra.size.width
        let spot = f > 0 ? rear - 0.79 * maestro.size.width : rear - 0.21 * maestro.size.width
        maestro.go(to: spot) { [weak self] in
            guard let self else { return }
            for k in 0..<3 {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(k) * 0.62) { [weak self] in
                    guard let self, self.maestra.asleep else { return }
                    self.maestro.act(.swipe, for: 0.5, facing: f)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) { [weak self] in
                guard let self, self.maestra.asleep else { return }
                self.maestra.startle()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in self?.chase(runner: self?.maestro) }
            }
        }
        played("swat")
    }

    private func played(_ what: String) {
        lastPlay = what
        quietUntil = Date().addingTimeInterval(90)
    }

    /// guardia://pet/try/<what>: show one now (claude, meal, feed, chase, groom, swat, plug, laser, nap).
    func show(_ what: String) {
        switch what {
        case "claude": handBack("DESKTOP")
        case "meal": maestro.askForFood(); maestra.askForFood()
        case "feed": maestro.feedNow(); maestra.feedNow()
        case "nap": maestra.nap(for: 60)
        case "laser": maestro.playLaser(); maestra.playLaser()
        case "chase": chase()
        case "groom": groom()
        case "swat": maestra.nap(for: 60); DispatchQueue.main.asyncAfter(deadline: .now() + 9) { [weak self] in self?.swatTail() }
        case "plug": plugged()
        default: break
        }
    }

    var debugState: [String: Any] { ["lastPlay": lastPlay, "quietFor": max(0, quietUntil.timeIntervalSinceNow)] }
}
