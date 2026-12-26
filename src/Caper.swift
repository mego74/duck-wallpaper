// The thief duck: raises the alarm, shoves desktop icons up and down, and has to be carried to the bin.
import SpriteKit

final class Caper {
    // Supplied by the app. Positions are in scene coordinates.
    var load: (@escaping ([(String, CGPoint)]) -> Void) -> Void = { $0([]) }
    var shove: (String, CGPoint, CGPoint) -> Void = { _, _, _ in }
    var restore: () -> Void = {}
    var alarm: () -> Void = {}

    private(set) var duck: Duck?, active = false, holding = false
    private var icons: [String: CGPoint] = [:], goal: String?, timer: CGFloat = rnd(180, 360)
    private var pause: CGFloat = 0, shoving: CGFloat = 0, shoveFrom = CGPoint.zero, shoveTo = CGPoint.zero, held: CGFloat = 0, grabbedAt = CGPoint.zero, chatter: CGFloat = 3, slips = 0, casing: CGFloat = 0
    private var bin = SKNode(), lid = SKSpriteNode(), glow: SKSpriteNode?

    func binSpot(_ g: Game) -> CGPoint { P(g.size.width * 0.62, g.yBot + 6) }

    func start(_ g: Game) {
        guard !active else { return }
        active = true; alarm(); Sound.play(Sound.siren, volume: 0.22)
        let e = SKSpriteNode(texture: Tex.t(render(294, 191, scale: 1) { c in      // red edges
            for i in 0..<26 { c.stroke(rr(CGFloat(i), CGFloat(i), 294 - 2 * CGFloat(i), 191 - 2 * CGFloat(i), 4), rgb(0xFF1F2F, 0.85 * pow(1 - CGFloat(i) / 26, 2)), 1.3) } }), size: g.size)
        e.position = P(g.size.width / 2, g.size.height / 2); e.zPosition = 1950; e.alpha = 0; g.addChild(e); glow = e
        e.run(.sequence([.repeat(.sequence([.fadeAlpha(to: 1, duration: 0.3), .fadeAlpha(to: 0.15, duration: 0.3)]), count: 8), .fadeAlpha(to: 0.3, duration: 0.4)]))
        // bin
        bin = SKNode(); let spot = binSpot(g)
        for (d, z) in [(binBack, -0.2), (binFront, 0.4)] as [((CGContext) -> Void, CGFloat)] { let s = SKSpriteNode(texture: Tex.t(render(150, 190, d)), size: CGSize(width: 150, height: 190)); s.anchorPoint = P(0.5, 5 / 190); s.zPosition = z; bin.addChild(s) }
        lid = SKSpriteNode(texture: Tex.t(binLid()), size: CGSize(width: 130, height: 40)); lid.anchorPoint = P(0.95, 0.2); lid.position = P(60, 122); lid.zPosition = 0.5; lid.zRotation = -1.9; bin.addChild(lid)
        bin.position = P(spot.x, -220); bin.zPosition = 1380; bin.setScale(1.1); g.addChild(bin)
        let up = SKAction.move(to: spot, duration: 0.6); up.timingMode = .easeOut; bin.run(up)
        // thief
        let d = Duck(kind: .plain, hat: .burglar); d.size = 1; d.position = P(-90, g.yTop - 60); d.setScale(0.95); d.zPosition = 1390; g.addChild(d); duck = d
        goal = nil; pause = 0.2; shoving = 0; holding = false; chatter = 2.5; icons = [:]; slips = 1; casing = 3; d.isHidden = true
        load { [weak self] l in guard let s = self, s.active, s.duck != nil else { self?.restore(); return }; s.icons = Dictionary(l, uniquingKeysWith: { a, _ in a }); s.casing = min(s.casing, 0.8) }
    }

    /// Runs the clock while nothing is being drawn. True when it is time to appear.
    func tick(_ dt: CGFloat) -> Bool { if !active { timer -= dt }; return !active && timer <= 0 }

    func update(_ g: Game, _ dt: CGFloat, _ c: CGPoint, _ live: Bool) {
        guard active else { if !g.flooding && !g.dancing { timer -= dt }; if timer <= 0 { timer = rnd(360, 900); start(g) }; return }
        guard let d = duck, d.state == .roam || holding else { return }
        if casing > 0 {                                         // alarm first, then he comes in on the icons' side
            casing -= dt; guard casing <= 0 else { return }
            let mean = icons.isEmpty ? 0 : icons.values.reduce(0) { $0 + $1.x } / CGFloat(icons.count), right = mean > g.size.width / 2
            d.position = P(right ? g.size.width + 80 : -80, g.size.height * 0.45); d.isHidden = false
        }
        d.scared = max(0, d.scared - dt)
        if holding {
            held += dt; d.position = P(c.x, c.y - 62); d.flip.zRotation = 0.25 * sin(held * 16); d.phase += dt * 26; d.legs[0].zRotation = sin(d.phase); d.legs[1].zRotation = -sin(d.phase); d.wing.zRotation = 0.7 * sin(d.phase); d.lift.position.y = 0
            bin.setScale(overBin(g, c) ? 1.2 : 1.1)
            if held > 9 { drop(g); g.say(d, "butterfingers!") }
            return
        }
        chatter -= dt
        if chatter <= 0 { chatter = rnd(5, 9); g.say(d, ["feng shui!", "this goes HERE", "who needs order?", "chaos!", "you'll never find it now", "Run, Ahmed is coming!"].randomElement()!, hold: 1.3) }
        let q = hypot(d.position.x - c.x, d.position.y + 50 - c.y)
        var want = CGVector.zero
        if live && q < (d.scared > 0 ? 240 : 170) {          // dodge
            if shoving > 0 { shoving = 0; d.position = clamp(g, d.position) }
            if d.scared <= 0 { g.say(d, ["Run, Ahmed is coming!", "yikes!", "you saw nothing", "catch me!"].randomElement()!, hold: 0.9) }
            d.scared = 0.8; d.stamina = max(0, d.stamina - dt * 0.25)
            var x = (d.position.x - c.x) / max(1, q), y = (d.position.y + 50 - c.y) / max(1, q); let m: CGFloat = 150
            if d.position.x < m { x += (m - d.position.x) / m * 1.7 } else if d.position.x > g.size.width - m { x -= (d.position.x - g.size.width + m) / m * 1.7 }
            let top = g.size.height - 170; if d.position.y < g.yBot + m { y += (g.yBot + m - d.position.y) / m * 1.5 } else if d.position.y > top - m { y -= (d.position.y - top + m) / m * 1.5 }
            let l = max(0.2, hypot(x, y)), sp = 700 * (0.45 + 0.55 * d.stamina); want = CGVector(dx: x / l * sp, dy: y / l * sp); goal = nil; pause = 0.3
        } else if shoving > 0 {                                 // pushing an icon
            shoving -= dt; let u = 1 - max(0, shoving) / 0.55
            d.position = P(shoveFrom.x, lerp(shoveFrom.y, shoveTo.y, u)); d.vel = CGVector(dx: 0, dy: 300); d.mood = .calm; d.animate(dt); d.wing.zRotation = -0.6
            if shoving <= 0 { d.vel = .zero; pause = rnd(0.1, 0.6) }
            return
        } else {
            d.stamina = min(1, d.stamina + dt * 0.35); pause -= dt
            if pause <= 0 {
                if goal == nil { goal = icons.keys.randomElement(); if goal == nil { d.target = P(rnd(120, g.size.width - 120), rnd(g.yBot, g.size.height - 260)) } }
                let t = goal.flatMap { icons[$0] }.map { stand(g, $0) } ?? d.target, x = t.x - d.position.x, y = t.y - d.position.y, l = hypot(x, y)
                if l > 12 { want = CGVector(dx: x / l * 520, dy: y / l * 520) }
                else if let n = goal, let a = icons[n] {
                    // up or down by one to three rows, whichever way has room
                    let lo = g.dockInset + 70, hi = g.size.height - 110, by = rnd(100, 300); var y1 = Bool.random() ? a.y + by : a.y - by
                    if y1 > hi || y1 < lo { y1 = a.y > (lo + hi) / 2 ? a.y - by : a.y + by }
                    let b = P(a.x, max(lo, min(hi, y1))); icons[n] = b; shove(n, a, b); shoveFrom = d.position; shoveTo = stand(g, b); shoving = 0.55; goal = nil; d.facing = 1; Sound.play(Sound.pop, volume: 0.12); return
                } else { pause = rnd(0.4, 1) }
            }
        }
        let k = min(1, dt * 9); d.vel.dx += (want.dx - d.vel.dx) * k; d.vel.dy += (want.dy - d.vel.dy) * k
        d.position = clamp(g, P(d.position.x + d.vel.dx * dt, d.position.y + d.vel.dy * dt), entering: d.position.x < 50 || d.position.x > g.size.width - 50)
        if abs(d.vel.dx) > 14 { d.facing = d.vel.dx > 0 ? 1 : -1 }
        d.mood = d.scared > 0 ? .panic : .calm; d.animate(dt)
    }
    /// Beside the icon, so it stays visible.
    private func stand(_ g: Game, _ i: CGPoint) -> CGPoint { clamp(g, P(i.x - 88, i.y - 48)) }
    private func clamp(_ g: Game, _ p: CGPoint, entering: Bool = false) -> CGPoint { P(entering ? p.x : max(50, min(g.size.width - 50, p.x)), max(g.yBot - 10, min(g.size.height - 160, p.y))) }
    private func overBin(_ g: Game, _ p: CGPoint) -> Bool { let b = binSpot(g); return abs(p.x - b.x) < 95 && p.y > b.y - 10 && p.y < b.y + 260 }

    func wants(_ p: CGPoint) -> Bool { holding || (duck.map { $0.state == .roam && hypot($0.position.x - p.x, $0.position.y + 50 - p.y) < 115 } ?? false) }
    /// Press to grab. Works as a drag, or as click to pick up and click again to drop.
    func press(_ g: Game, _ p: CGPoint) -> Bool {
        if holding { letGo(g, p); return true }
        guard let d = duck, d.state == .roam, casing <= 0, hypot(d.position.x - p.x, d.position.y + 50 - p.y) < 78 else { return false }
        if slips > 0 {                                          // fresh out of the bath
            slips -= 1; d.scared = 1.4; d.stamina = 1; d.mood = .panic; shoving = 0; goal = nil; Sound.play(Sound.boing); g.say(d, "too soapy!")
            g.burst(P(d.position.x, d.position.y + 50), Tex.drop, [rgb(0xBFEFFF), rgb(0xFFFFFF)], n: 18, r: 110, size: 15)
            let l = max(1, hypot(d.position.x - p.x, d.position.y + 50 - p.y)); d.vel = CGVector(dx: (d.position.x - p.x) / l * 800 + (p.x > g.size.width / 2 ? -500 : 500), dy: (d.position.y + 50 - p.y) / l * 500); return true
        }
        holding = true; held = 0; grabbedAt = p; d.state = .held; d.mood = .panic; d.shadow.isHidden = true; d.zPosition = 1600; shoving = 0; Sound.play(Sound.quack)
        g.say(d, ["unhand me!", "not the bin!", "I was tidying!"].randomElement()!); return true
    }
    func release(_ g: Game, _ p: CGPoint) { if holding && !(held < 0.35 && hypot(p.x - grabbedAt.x, p.y - grabbedAt.y) < 14) { letGo(g, p) } }
    private func letGo(_ g: Game, _ p: CGPoint) { if overBin(g, p) { jail(g) } else { drop(g); if let d = duck { g.say(d, "ha! missed the bin") } } }
    private func drop(_ g: Game) {
        guard let d = duck else { return }
        holding = false; d.state = .roam; d.shadow.isHidden = false; d.zPosition = 1390; d.flip.zRotation = 0; d.stamina = 1; d.scared = 0.8; d.vel = .zero; d.position = clamp(g, d.position); bin.setScale(1.1)
    }
    private func jail(_ g: Game) {
        guard let d = duck else { return }
        holding = false; d.state = .held; bin.setScale(1.1); let b = binSpot(g)
        g.toss(d, to: P(b.x - 6, b.y + 20), height: 60, time: 0.45, spin: 2 * .pi, scale: 0.75, z: bin.zPosition + 0.1) { [weak self, weak g] in guard let s = self, let g = g else { return }
            d.isHidden = true; Sound.play(Sound.clang, volume: 0.3); s.lid.run(.rotate(toAngle: 0, duration: 0.12)); s.restore()
            g.score += 10; g.float("BUSTED +10", at: P(b.x, b.y + 190)); g.burst(P(b.x, b.y + 140), Tex.star, [rgb(0xFFD23A), rgb(0xFFFFFF)], n: 24, r: 150, size: 22)
            let shake = SKAction.sequence([.rotate(toAngle: 0.06, duration: 0.06), .rotate(toAngle: -0.06, duration: 0.1), .rotate(toAngle: 0, duration: 0.06)])
            s.bin.run(.sequence([.wait(forDuration: 1), shake, shake, .wait(forDuration: 0.8), shake, shake, .wait(forDuration: 1.5), .moveTo(y: -240, duration: 0.6), .removeFromParent()]))
            s.glow?.run(.sequence([.fadeOut(withDuration: 0.4), .removeFromParent()])); s.glow = nil
            g.run(.sequence([.wait(forDuration: 6), .run { [weak s] in s?.duck?.removeFromParent(); s?.duck = nil; s?.active = false; s?.timer = rnd(360, 900) }]))
        }
    }
}
