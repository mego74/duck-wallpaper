import AppKit
import SpriteKit

/// Textures are made once and shared.
final class Tex {
    static func t(_ i: CGImage) -> SKTexture { let x = SKTexture(cgImage: i); x.filteringMode = .linear; x.usesMipmaps = true; return x }
    static let body: [Mood: SKTexture] = [.calm: t(duckImage(.calm)), .panic: t(duckImage(.panic)), .sleep: t(duckImage(.sleep))]
    static let gold: [Mood: SKTexture] = [.calm: t(duckImage(.calm, gold: true)), .panic: t(duckImage(.panic, gold: true)), .sleep: t(duckImage(.sleep, gold: true))]
    static let wing = t(wingImage(gold: false)), wingGold = t(wingImage(gold: true)), leg = t(legImage())
    static let hats: [Hat: SKTexture] = Dictionary(uniqueKeysWithValues: Hat.allCases.map { ($0, t(hatImage($0))) })
    static let box = t(boxImage()), board = t(boardImage()), bread = t(breadImage())
    static let goose = t(gooseImage(honk: false)), gooseHonk = t(gooseImage(honk: true))
    static let shadow = t(render(100, 30) { c in c.radial(ell(50, 15, 50, 15), [rgb(0x06262E, 0.5), rgb(0x06262E, 0)], at: P(50, 15), r: 50) })
    static let star = t(render(30, 30) { c in c.fill(duckwallpaper_star(), rgb(0xFFFFFF)) })
    static let drop = t(render(20, 20) { c in c.oval(10, 10, 8, 8, rgb(0xFFFFFF, 0.85)); c.oval(7, 13, 2.5, 2.5, rgb(0xFFFFFF)) })
}
private func duckwallpaper_star() -> CGPath { star(15, 14, 14) }

enum Kind { case plain, gold, box, skate, chonk }
enum DuckState { case roam, held, tub }     // held: an animation owns the duck

final class Duck: SKNode {
    let kind0: Kind
    var hp0: Int { kind0 == .chonk ? 3 : 1 }
    var kind: Kind
    let hat: Hat
    var state = DuckState.roam
    var vel = CGVector.zero, target = CGPoint.zero, wait: CGFloat = 0
    var stamina: CGFloat = 1, phase = rnd(0, 6), hp: Int, size: CGFloat, scared: CGFloat = 0, leapCool: CGFloat = 0, talkCool = rnd(4, 14)
    var asleep = false, slot = -1
    let lift = SKNode(), flip = SKNode(), shadow = SKSpriteNode(texture: Tex.shadow)
    let bodyN: SKSpriteNode, wing: SKSpriteNode, hatN: SKSpriteNode, legs: [SKSpriteNode]
    var extra: SKSpriteNode?
    var mood = Mood.calm { didSet { if mood != oldValue { bodyN.texture = (kind0 == .gold ? Tex.gold : Tex.body)[mood] } } }
    var facing: CGFloat = 1 { didSet { flip.xScale = facing; if kind == .box { extra?.xScale = facing } } }   // box lettering stays readable

    init(kind: Kind, hat: Hat) {
        self.kind = kind; kind0 = kind; self.hat = hat
        hp = kind == .chonk ? 3 : 1; size = kind == .chonk ? 1.75 : kind == .gold ? 0.85 : rnd(0.86, 1.06)
        let sz = CGSize(width: duckW, height: duckH), g = kind == .gold
        bodyN = SKSpriteNode(texture: (g ? Tex.gold : Tex.body)[.calm], size: sz); bodyN.anchorPoint = duckAnchor
        hatN = SKSpriteNode(texture: Tex.hats[hat], size: sz); hatN.anchorPoint = duckAnchor
        wing = SKSpriteNode(texture: g ? Tex.wingGold : Tex.wing, size: CGSize(width: 56, height: 40)); wing.anchorPoint = P(0.88, 0.6); wing.position = P(8, 44)
        legs = (0..<2).map { i in let l = SKSpriteNode(texture: Tex.leg, size: CGSize(width: 30, height: 28)); l.anchorPoint = P(0.4, 0.9); l.position = P(i == 0 ? 10 : -14, 18); return l }
        super.init()
        shadow.size = CGSize(width: 116, height: 26); shadow.position = P(-2, 2); addChild(shadow)
        addChild(lift); lift.addChild(flip)
        legs[1].color = .black; legs[1].colorBlendFactor = 0.2
        for (i, n) in [legs[1], bodyN, legs[0], hatN, wing].enumerated() { n.zPosition = CGFloat(i) * 0.1; flip.addChild(n) }
        legs[0].zPosition = -0.05
        if kind == .box { let b = SKSpriteNode(texture: Tex.box, size: sz); b.anchorPoint = duckAnchor; b.zPosition = 0.8; flip.addChild(b); extra = b; bodyN.isHidden = true; hatN.isHidden = true; wing.isHidden = true }
        if kind == .skate { let b = SKSpriteNode(texture: Tex.board, size: CGSize(width: 140, height: 30)); b.position = P(-2, 8); b.zPosition = -0.1; flip.addChild(b); extra = b; legs.forEach { $0.position.y += 14 }; for n in [bodyN, hatN, wing] { n.position.y += 14 } }
    }
    required init?(coder: NSCoder) { fatalError() }

    func dropExtra() {
        guard let e = extra, let s = scene else { return }
        let p = e.parent!.convert(e.position, to: s), sc = xScale
        e.removeFromParent(); extra = nil; e.position = p; e.setScale(sc); e.zPosition = 1500; s.addChild(e)
        let dx = rnd(-160, 160), up = SKAction.moveBy(x: dx, y: 200, duration: 0.35), dn = SKAction.moveBy(x: dx, y: -260, duration: 0.45)
        up.timingMode = .easeOut; dn.timingMode = .easeIn
        e.run(.sequence([.group([.sequence([up, dn]), .rotate(byAngle: rnd(-7, 7), duration: 0.8), .sequence([.wait(forDuration: 0.55), .fadeOut(withDuration: 0.25)])]), .removeFromParent()]))
        if kind == .box { bodyN.isHidden = false; hatN.isHidden = false; wing.isHidden = false }
        if kind == .skate { legs.forEach { $0.position.y -= 14 }; for n in [bodyN, hatN, wing] { n.position.y -= 14 } }
        kind = .plain
    }
    /// Legs, waddle and wing for the current speed.
    func animate(_ dt: CGFloat) {
        let sp = hypot(vel.dx, vel.dy), run = min(1, sp / 260)
        phase += dt * (sp < 6 ? 2.2 : 7 + 17 * run)
        if asleep { flip.zRotation = 0; bodyN.yScale = 1 + 0.025 * sin(phase); legs.forEach { $0.zRotation = 0 }; wing.zRotation = 0; return }
        bodyN.yScale = 1
        if kind == .skate { flip.zRotation = 0.05 * sin(phase * 0.3) + 0.1 * run; legs.forEach { $0.zRotation = 0 }; wing.zRotation = -0.7 * run; return }
        let a = sp < 6 ? 0 : 0.45 + 0.5 * run
        legs[0].zRotation = a * sin(phase); legs[1].zRotation = -a * sin(phase)
        flip.zRotation = (sp < 6 ? 0.015 : 0.07) * sin(phase) * facing
        lift.position.y = sp < 6 ? 0 : abs(sin(phase)) * (3 + 6 * run)
        wing.zRotation = scared > 0 ? -0.5 + 0.55 * sin(phase * 2) : 0.04 * sin(phase)
    }
}

final class Game: SKScene {
    // Supplied by the app (or by the test harness).
    var cursor: () -> (pos: CGPoint, onDesktop: Bool) = { (.zero, false) }
    var onHover: (Bool) -> Void = { _ in }
    var onScore: (Int) -> Void = { _ in }
    var dockInset: CGFloat = 90
    var score = 0 { didSet { onScore(score) } }

    private(set) var ducks: [Duck] = []
    private(set) var goose: SKSpriteNode?
    private(set) var flooding = false, dancing = false
    private var gooseHP = 3, gooseBusy = false, gooseTimer: CGFloat = rnd(100, 170), spawnTimer: CGFloat = 0
    private var lastShout: TimeInterval = 0
    private var ignored: CGFloat = 0, partied = false      // time since you last clicked or chased a duck
    private var now0: TimeInterval { last }
    private var last: TimeInterval = 0, idle: CGFloat = 0, lastCursor = CGPoint.zero, gathered = false, quietTimer: CGFloat = 5
    private var tub = SKNode(), plaque = SKLabelNode(), poster = SKSpriteNode(), slots = [Duck?](repeating: nil, count: 10)
    private(set) var wanted = Hat.shades
    private var posterBusy = false
    let flock = 7
    let caper = Caper()

    var yTop: CGFloat { floor(size.height * 0.5) - 82 }
    var yBot: CGFloat { min(dockInset + 12, yTop - 120) }
    var tubBase: CGPoint { P(tubX(size.width), floor(size.height * 0.5) - 70) }
    var loo: CGPoint { P(toiletX(size.width), floor(size.height * 0.5) - 55) }
    func depth(_ y: CGFloat) -> CGFloat { lerp(1.02, 0.66, max(0, min(1, (y - yBot) / (yTop - yBot)))) }
    var loose: [Duck] { ducks.filter { $0.state == .roam } }
    var bathing: Int { slots.compactMap { $0 }.count }

    func setUp() {
        backgroundColor = .clear; anchorPoint = .zero; scaleMode = .fill
        func sprite(_ w: CGFloat, _ h: CGFloat, _ d: @escaping (CGContext) -> Void) -> SKSpriteNode { let s = SKSpriteNode(texture: Tex.t(render(w, h, d)), size: CGSize(width: w, height: h)); s.anchorPoint = P(0.5, 5 / h); return s }
        for (d, z) in [(tubBack, 100), (tubFront, 140)] as [((CGContext) -> Void, CGFloat)] { let s = sprite(tubW, tubH, d); s.zPosition = z; tub.addChild(s) }
        tub.position = tubBase; addChild(tub)
        plaque = SKLabelNode(fontNamed: "ChalkboardSE-Bold"); plaque.fontSize = 34; plaque.fontColor = NSColor(cgColor: rgb(0xE05A1F)); plaque.verticalAlignmentMode = .center; plaque.position = P(0, 76); plaque.zPosition = 141; tub.addChild(plaque)
        for (d, z) in [(toiletBack, 100), (toiletFront, 140)] as [((CGContext) -> Void, CGFloat)] { let s = sprite(150, 230, d); s.zPosition = z; s.position = loo; addChild(s) }
        poster.position = P(size.width * 0.338, size.height * 0.76); poster.size = CGSize(width: 140, height: 190); poster.anchorPoint = P(0.5, 0.97); poster.position.y += 90; poster.zPosition = 50; poster.zRotation = 0.03; addChild(poster)
        let kinds: [Kind] = [.plain, .plain, .box, .plain, .skate, .chonk, .plain]
        var hats = Hat.allCases.filter { $0 != .santa && $0 != .burglar && $0 != .diva }.shuffled(); if Calendar.current.component(.month, from: Date()) == 12 { hats.insert(.santa, at: 0) }
        for i in 0..<flock { let d = add(kinds[i], hats[i]); d.position = P(size.width * (0.14 + 0.12 * CGFloat(i)) + rnd(-30, 30), rnd(yBot, yTop)); d.target = d.position; d.facing = Bool.random() ? 1 : -1 }
        newPoster(); countTub()
    }
    private func add(_ k: Kind, _ h: Hat) -> Duck { let d = Duck(kind: k, hat: h); ducks.append(d); addChild(d); return d }
    /// Dims the props with the room after dark.
    func setNight(_ on: Bool) {
        let c = NSColor(srgbRed: 0.68, green: 0.70, blue: 0.86, alpha: 1)
        for n in tub.children + children where n is SKSpriteNode { let s = n as! SKSpriteNode; if s === poster || s.zPosition == 100 || s.zPosition == 140 { s.color = c; s.colorBlendFactor = on ? 1 : 0 } }
    }
    /// The tub shows how many ducks are in it now. The running score lives in the menu.
    private(set) var tubCount = -1
    private func countTub() {
        let n = slots.filter { $0?.state == .tub }.count; guard n != tubCount else { return }
        tubCount = n; plaque.text = "\(n)"; plaque.removeAllActions(); plaque.run(.sequence([.scale(to: 1.5, duration: 0.1), .scale(to: 1, duration: 0.2)]))
    }

    // MARK: Frame

    private(set) var frames = 0
    override func update(_ now: TimeInterval) {
        frames += 1
        let dt = CGFloat(min(0.05, max(0, last == 0 ? 0 : now - last))); last = now
        let c = cursor()
        if hypot(c.pos.x - lastCursor.x, c.pos.y - lastCursor.y) > 5 {
            if gathered && c.onDesktop { scatter(from: c.pos) }
            for d in ducks where d.asleep && (c.onDesktop && dist(d, c.pos) < 260) { wake(d) }
            idle = 0; gathered = false; lastCursor = c.pos
        } else if c.onDesktop { idle += dt } else { idle = 0; gathered = false }
        onHover(c.onDesktop && wants(c.pos))

        for d in ducks where d.state == .roam { step(d, dt, c.pos, c.onDesktop) }
        if idle > 9 && !flooding && !dancing { gather(c.pos) }

        if ducks.contains(where: { $0.scared > 0 }) { touched() } else if !dancing && !flooding && !caper.active && goose == nil { ignored += dt }
        if ignored >= 60 && !partied && !dancing && !flooding && !caper.active { partied = true; disco(music: c.onDesktop) }
        countTub()
        caper.update(self, dt, c.pos, c.onDesktop)
        spawnTimer -= dt
        if spawnTimer <= 0 && !flooding && !dancing && ducks.filter({ $0.state != .tub }).count < flock { spawnTimer = 2.6; spawn() }
        gooseTimer -= dt
        if gooseTimer <= 0 { gooseTimer = rnd(110, 200); if bathing >= 3 { releaseGoose() } }
        quietTimer -= dt
        if quietTimer <= 0 { quietTimer = rnd(9, 18); if !gathered, let d = loose.filter({ !$0.asleep && $0.kind != .box && $0.scared <= 0 }).randomElement() { mutter(d) } }
    }
    private func dist(_ d: Duck, _ p: CGPoint) -> CGFloat { hypot(d.position.x - p.x, (d.position.y + 45 * d.xScale - p.y) * 1.25) }
    private func clampFloor(_ p: CGPoint) -> CGPoint { P(max(60, min(size.width - 60, p.x)), max(yBot, min(yTop, p.y))) }
    private func randomSpot() -> CGPoint { P(rnd(70, size.width - 70), rnd(yBot, yTop)) }

    private func step(_ d: Duck, _ dt: CGFloat, _ c: CGPoint, _ live: Bool) {
        d.scared = max(0, d.scared - dt); d.leapCool = max(0, d.leapCool - dt)
        let q = dist(d, c), night = isNight
        var want = CGVector.zero
        if dancing {
            d.asleep = false; d.mood = .calm; d.vel = .zero; d.phase += dt
            d.lift.position.y = abs(sin(CGFloat(last) * .pi * 2)) * 34; d.flip.zRotation = 0.28 * sin(CGFloat(last) * .pi * 2); d.wing.zRotation = -0.6 + 0.6 * sin(CGFloat(last) * .pi * 4)
            if Int(last * 2) % 4 == 0 { d.facing = 1 } else if Int(last * 2) % 4 == 2 { d.facing = -1 }
            place(d); return
        }
        if d.asleep { d.vel = .zero; d.animate(dt); place(d); return }
        if live && !gathered && idle < 6 && d.kind == .box && q < 230 { d.vel = .zero; d.wait = 0.8; d.lift.position.y = 0; d.flip.zRotation = 0; place(d); return } // perfectly normal box
        if live && !gathered && idle < 6 && q < (d.scared > 0 ? 250 : 175) {
            if d.scared <= 0 && now0 - lastShout > 0.9 && Int.random(in: 0..<2) == 0 { lastShout = now0; say(d, ["AAAAA", "nope nope nope", "not today!", "it has a cursor!", "Run, Ahmed is coming!", "Run, Ahmed is coming!", "I'm too yellow to die"].randomElement()!) }
            d.scared = 0.7
            var ax = d.position.x - c.x, ay = (d.position.y + 45 * d.xScale - c.y) * 1.2
            let l = max(1, hypot(ax, ay)); ax /= l; ay /= l
            let m: CGFloat = 130                                  // steer along the walls, not into them
            if d.position.x < m { ax += (m - d.position.x) / m * 1.6 } else if d.position.x > size.width - m { ax -= (d.position.x - size.width + m) / m * 1.6 }
            if d.position.y < yBot + 60 { ay += (yBot + 60 - d.position.y) / 60 * 0.9 } else if d.position.y > yTop - 60 { ay -= (d.position.y - yTop + 60) / 60 * 0.9 }
            ax += 0.35 * sin(d.phase * 0.35)                      // a bit of zigzag
            let l2 = max(0.2, hypot(ax, ay)), sp: CGFloat = (d.kind == .gold ? 520 : d.kind == .skate ? 500 : d.kind == .chonk ? 230 : 440) * (0.38 + 0.62 * d.stamina)
            want = CGVector(dx: ax / l2 * sp, dy: ay / l2 * sp * 0.72)
            d.stamina = max(0, d.stamina - dt * 0.42)
            let cornered = d.position.x < 80 || d.position.x > size.width - 80
            if cornered && q < 105 && d.leapCool <= 0 && d.kind != .chonk { leap(d, over: c); return }
        } else {
            d.stamina = min(1, d.stamina + dt * 0.3)
            let dx = d.target.x - d.position.x, dy = d.target.y - d.position.y, l = hypot(dx, dy)
            if l < 14 {
                d.wait -= dt
                if d.wait <= 0 && !gathered {
                    if night && Int.random(in: 0..<4) == 0 { sleep(d) } else { d.target = randomSpot(); d.wait = rnd(0.6, 3.5) }
                }
            } else { let sp: CGFloat = gathered ? 120 : d.kind == .skate ? 150 : d.kind == .box ? 45 : 62; want = CGVector(dx: dx / l * sp, dy: dy / l * sp) }
        }
        let k = min(1, dt * 9)
        d.vel.dx += (want.dx - d.vel.dx) * k; d.vel.dy += (want.dy - d.vel.dy) * k
        d.position = clampFloor(P(d.position.x + d.vel.dx * dt, d.position.y + d.vel.dy * dt))
        if abs(d.vel.dx) > 14 { d.facing = d.vel.dx > 0 ? 1 : -1 } else if gathered && idle > 9 { d.facing = lastCursor.x > d.position.x ? 1 : -1 }
        d.mood = d.scared > 0 ? .panic : .calm
        d.animate(dt); place(d)
    }
    private func place(_ d: Duck) { d.setScale(depth(d.position.y) * d.size); d.zPosition = 1000 - d.position.y * 0.5 }
    var isNight: Bool { let h = Calendar.current.component(.hour, from: Date()); return h >= 22 || h < 6 }

    // MARK: Saving power

    /// Something is happening that should be seen through.
    var busy: Bool { caper.active || goose != nil || flooding || dancing || ducks.contains { $0.state == .held } }
    func nap() { gathered = false; for d in loose where d.kind != .box { d.vel = .zero; d.scared = 0; sleep(d) } }
    func wakeAll() { last = 0; for (i, d) in loose.filter({ $0.asleep }).enumerated() { wake(d, quietly: i > 1) } }
    /// Runs the clocks while drawing is stopped. True when an event is due.
    func tick(_ dt: CGFloat) -> Bool {
        gooseTimer -= dt; if !partied { ignored += dt }
        let thief = caper.tick(dt); return thief || (ignored >= 60 && !partied) || (gooseTimer <= 0 && bathing >= 3)
    }

    // MARK: Gags

    /// Leave the cursor still and the flock creeps up to inspect it.
    private func gather(_ c: CGPoint) {
        if !gathered {
            gathered = true
            let l = loose.filter { !$0.asleep }, ctr = clampFloor(c)
            for (i, d) in l.enumerated() { let a = CGFloat(i) / CGFloat(max(1, l.count)) * 2 * .pi; d.target = clampFloor(P(ctr.x + cos(a) * 165, ctr.y - 50 + sin(a) * 85)); d.wait = 1 }
            let lines = ["is it asleep?", "poke it", "you poke it", "it's so tiny", "shhh"].shuffled()
            for (i, d) in l.prefix(3).enumerated() { d.run(.sequence([.wait(forDuration: 4 + Double(i) * 2.2), .run { [weak self, weak d] in if let s = self, let d = d, s.gathered { s.say(d, lines[i]) } }])) }
        } else if idle > 50 { for d in loose where !d.asleep && d.kind != .box && Int.random(in: 0..<240) == 0 { sleep(d) } }
    }
    private func scatter(from c: CGPoint) {
        for d in loose { wake(d, quietly: true); if dist(d, c) < 380 && d.kind != .box { d.stamina = 1; d.scared = 1; say(d, "!", big: true, hold: 0.5); d.target = randomSpot(); d.wait = 0
            d.vel = CGVector(dx: (d.position.x - c.x) * 3, dy: (d.position.y - c.y) * 2) } }
    }
    private func sleep(_ d: Duck) {
        guard !d.asleep, d.kind != .box else { return }
        d.asleep = true; d.mood = .sleep; d.lift.position.y = d.kind == .skate ? 0 : -8; d.legs.forEach { $0.isHidden = d.kind != .skate }
        d.run(.repeatForever(.sequence([.run { [weak self, weak d] in guard let s = self, let d = d else { return }
            let z = SKLabelNode(fontNamed: "ChalkboardSE-Bold"); z.text = "z"; z.fontSize = 26; z.position = P(d.position.x + 30 * d.xScale, d.position.y + 105 * d.xScale); z.zPosition = 1600; s.addChild(z)
            z.run(.sequence([.group([.moveBy(x: 22, y: 50, duration: 1.6), .scale(to: 1.5, duration: 1.6), .fadeOut(withDuration: 1.6)]), .removeFromParent()])) }, .wait(forDuration: 1.3)])), withKey: "zzz")
    }
    private func wake(_ d: Duck, quietly: Bool = false) {
        guard d.asleep else { return }
        d.asleep = false; d.removeAction(forKey: "zzz"); d.legs.forEach { $0.isHidden = false }; d.lift.position.y = 0; d.stamina = 1; d.wait = 0; if !quietly { say(d, "!", big: true, hold: 0.5) }
    }
    private func mutter(_ d: Duck) {
        let special: String? = d.hat == .moustache ? "needs more experiments" : d.hat == .wizard ? "just one more prompt" : d.hat == .cone ? "still compiling..." : d.kind == .chonk ? "I'm big-feathered" : d.hat == .crown ? "my GPU. mine." : nil
        if let s = special, Bool.random() { say(d, s); return }
        say(d, ["shouldn't you be working?", "too slow", "do you even click?", "nice wallpaper", "who tiled this?", "is that tab really important?", "I know what you googled", "bread?", "quack", "47 unread emails, huh"].randomElement()!)
    }
    private(set) var said: [String] = []      // recent lines, for the self-test
    func say(_ d: Duck, _ s: String, big: Bool = false, hold: Double = 1.6) {
        said = said.suffix(40) + [s]
        d.childNode(withName: "say")?.removeFromParent()
        let l = SKLabelNode(fontNamed: "ChalkboardSE-Bold"); l.text = s; l.fontSize = big ? 44 : 20; l.fontColor = NSColor(cgColor: big ? rgb(0xE02F3F) : rgb(0x2A1B2E)); l.verticalAlignmentMode = .center; l.horizontalAlignmentMode = .center
        let n = SKNode(); n.name = "say"; let w = l.frame.width + 26
        let b = SKShapeNode(path: { let p = CGMutablePath(); p.addPath(rr(-w / 2, -17, w, 36, 16)); return p }()); b.fillColor = .white; b.strokeColor = .clear; b.isHidden = big
        let t = SKShapeNode(path: poly([P(-7, -15), P(9, -15), P(-2, -27)])); t.fillColor = .white; t.strokeColor = .clear; t.isHidden = big
        n.addChild(t); n.addChild(b); l.zPosition = 1; n.addChild(l)
        let inv = 1 / max(0.3, d.xScale), half = w / 2
        n.position = P(12, (d.hat == .none ? 128 : 160) + 14); n.zPosition = 900
        // keep it on screen
        let sx = d.position.x + 12 * d.xScale; if sx - half < 8 { n.position.x += (8 - sx + half) * inv } else if sx + half > size.width - 8 { n.position.x -= (sx + half - size.width + 8) * inv }
        n.setScale(0.1); d.addChild(n)
        n.run(.sequence([.scale(to: inv * 1.12, duration: 0.1), .scale(to: inv, duration: 0.07), .wait(forDuration: hold), .fadeOut(withDuration: 0.2), .removeFromParent()]))
    }
    func burst(_ p: CGPoint, _ tex: SKTexture, _ colors: [CGColor], n: Int, r: CGFloat, size s: CGFloat, gravity: CGFloat = 60) {
        for _ in 0..<n { let x = SKSpriteNode(texture: tex, size: CGSize(width: s, height: s)); x.color = NSColor(cgColor: colors.randomElement()!)!; x.colorBlendFactor = 1; x.position = p; x.zPosition = 1700; x.setScale(rnd(0.5, 1.2)); addChild(x)
            let a = rnd(0, 2 * .pi), q = r * rnd(0.4, 1), t = Double(rnd(0.4, 0.8)); let m = SKAction.moveBy(x: cos(a) * q, y: sin(a) * q, duration: t); m.timingMode = .easeOut
            x.run(.sequence([.group([m, .moveBy(x: 0, y: -gravity, duration: t), .rotate(byAngle: rnd(-4, 4), duration: t), .fadeOut(withDuration: t), .scale(to: 0.2, duration: t)]), .removeFromParent()])) }
    }
    /// Carries a duck along an arc, then hands it back.
    func toss(_ d: Duck, to: CGPoint, height: CGFloat, time: Double, spin: CGFloat, scale: CGFloat, z: CGFloat? = nil, done: @escaping () -> Void) {
        d.state = .held; d.shadow.isHidden = true; d.zPosition = 1500; d.lift.position.y = 0
        let a = d.position, s0 = d.xScale
        d.run(.sequence([.customAction(withDuration: time) { n, e in
            let u = min(1, e / CGFloat(time)); n.position = P(lerp(a.x, to.x, u), lerp(a.y, to.y, u) + height * 4 * u * (1 - u)); n.setScale(lerp(s0, scale, u))
            guard let k = n as? Duck else { return }
            k.flip.zRotation = spin * u; k.phase += 0.5; k.wing.zRotation = 0.7 * sin(k.phase); k.legs[0].zRotation = sin(k.phase); k.legs[1].zRotation = -sin(k.phase); if let z = z, u > 0.8 { k.zPosition = z }
        }, .run { [weak d] in d?.flip.zRotation = 0; d?.shadow.isHidden = false; done() }]), withKey: "toss")
    }
    private func leap(_ d: Duck, over c: CGPoint) {
        d.leapCool = 5; d.stamina = 0.9; d.mood = .panic; say(d, ["parkour!", "wheeee", "yoink"].randomElement()!, hold: 0.7)
        let dir: CGFloat = d.position.x < size.width / 2 ? 1 : -1, to = clampFloor(P(c.x + dir * 230, rnd(yBot, yTop))); d.facing = dir
        toss(d, to: to, height: 130, time: 0.7, spin: -dir * 2 * .pi, scale: depth(to.y) * d.size) { [weak d] in d?.state = .roam; d?.target = to }
    }
    private func spawn() {
        // The next duck is the wanted one if nobody loose matches the poster.
        let need = !ducks.contains { $0.state != .tub && $0.hat == wanted }, hat = need ? wanted : Hat.random(), r = Int.random(in: 0..<100)
        let d = add(r < 7 ? .gold : r < 21 ? .box : r < 36 ? .skate : r < 50 ? .chonk : .plain, hat)
        d.position = P(loo.x, loo.y + 62); d.zPosition = 120; d.setScale(0.3); d.mood = .panic; d.state = .held; d.shadow.isHidden = true
        burst(P(loo.x, loo.y + 95), Tex.drop, [rgb(0x9FE3FA), rgb(0xFFFFFF)], n: 14, r: 90, size: 14)
        let to = P(loo.x + rnd(-260, 260), rnd(yBot, yTop - 40))
        d.run(.sequence([.moveBy(x: 0, y: 24, duration: 0.45), .run { [weak self, weak d] in guard let s = self, let d = d else { return }
            s.toss(d, to: to, height: 170, time: 0.8, spin: to.x > s.loo.x ? -2 * .pi : 2 * .pi, scale: s.depth(to.y) * d.size) { [weak d] in d?.state = .roam; d?.target = to; d?.wait = 0.5 } }]))
    }

    // MARK: Clicking

    private func hit(_ p: CGPoint, pad: CGFloat) -> Duck? {
        ducks.filter { $0.state == .roam && hypot($0.position.x - p.x, $0.position.y + 52 * $0.xScale - p.y) < 62 * $0.xScale + pad }.min { dist($0, p) < dist($1, p) }
    }
    private func gooseHit(_ p: CGPoint) -> Bool { goose.map { hypot($0.position.x - p.x, $0.position.y + 90 - p.y) < 105 } ?? false }
    private var tubRect: CGRect { CGRect(x: tubBase.x - 170, y: tubBase.y, width: 340, height: 215) }
    /// True where a click belongs to the game and not to Finder.
    func wants(_ p: CGPoint) -> Bool { hit(p, pad: 42) != nil || gooseHit(p) || tubRect.contains(p) || poster.frame.contains(p) || flooding || caper.wants(p) }

    private func touched() { ignored = 0; partied = false }
    func click(_ p: CGPoint) {
        touched()
        if caper.press(self, p) { return }
        if gooseHit(p) { hitGoose(); return }
        if let d = hit(p, pad: 12) { got(d); return }
        if tubRect.contains(p) { Sound.play(Sound.splash, volume: 0.2); burst(P(p.x, tubBase.y + 160), Tex.drop, [rgb(0xBFEFFF), rgb(0xFFFFFF)], n: 10, r: 70, size: 13)
            for d in slots.compactMap({ $0 }) { d.run(.sequence([.wait(forDuration: Double(rnd(0, 0.2))), .moveBy(x: 0, y: 16, duration: 0.1), .moveBy(x: 0, y: -16, duration: 0.14)])) }
            if let d = slots.compactMap({ $0 }).randomElement() { Sound.play(Sound.squeak, volume: 0.18, rate: Float(rnd(0.8, 1.3))); say(d, ["occupied!", "do you mind?", "pass the soap", "it's warm. don't ask."].randomElement()!) }; return }
        if poster.frame.contains(p) { poster.run(.sequence([.rotate(toAngle: 0.14, duration: 0.08), .rotate(toAngle: -0.1, duration: 0.1), .rotate(toAngle: 0.03, duration: 0.1)])); return }
        // a miss
        burst(p, Tex.drop, [rgb(0xFFFFFF)], n: 5, r: 30, size: 8, gravity: 10)
        if let d = hit(p, pad: 60), Bool.random() { say(d, ["missed!", "so close", "ha", "ooh, nearly"].randomElement()!, hold: 0.8) }
    }
    private func got(_ d: Duck) {
        let mid = P(d.position.x, d.position.y + 55 * d.xScale)
        wake(d, quietly: true)
        if d.kind == .box { d.dropExtra(); d.stamina = 1; d.scared = 1.2; d.mood = .panic; Sound.play(Sound.pop); say(d, "how did you know?!"); burst(mid, Tex.star, [rgb(0xD9A871)], n: 8, r: 80, size: 16); return }
        d.hp -= 1
        if d.hp > 0 {    // the big one has a slow puncture
            d.size -= 0.36; d.stamina = 1; d.scared = 1; d.mood = .panic; Sound.play(Sound.raspberry); say(d, ["pffffft", "I'm losing pressure!"].randomElement()!)
            burst(mid, Tex.drop, [rgb(0xFFFFFF)], n: 14, r: 120, size: 12)
            let to = clampFloor(P(d.position.x + (Bool.random() ? 1 : -1) * rnd(200, 380), rnd(yBot, yTop)))
            toss(d, to: to, height: 90, time: 0.65, spin: 4 * .pi * (Bool.random() ? 1 : -1), scale: depth(to.y) * d.size) { [weak d] in d?.state = .roam; d?.target = to }
            return
        }
        if d.kind == .skate { d.dropExtra() }
        let prize = d.hat == wanted && !posterBusy, gold = d.kind0 == .gold, pts = (gold ? 5 : 1) + (prize ? 2 : 0), before = score
        score += pts;
        Sound.play(Sound.squeak, volume: 0.4, rate: Float(rnd(0.85, 1.25)))
        burst(mid, Tex.star, gold || prize ? [rgb(0xFFD23A), rgb(0xFFFFFF)] : [rgb(0xFFE45C), rgb(0xFF8FB0), rgb(0x7DE8E0)], n: gold || prize ? 26 : 12, r: 120, size: 22)
        if pts > 1 { float("+\(pts)", at: mid) }
        d.mood = .panic
        say(d, prize ? "you got the wrong duck!" : gold ? "I'm expensive!" : ["I have a family!", "tell my bubbles I love them", "I want my lawyer", "this is fowl play", "worth it", "I was a decoy!", "you'll never take me al", "my agent will hear of this", "not the bath!"].randomElement()!, hold: 1.1)
        if prize { bust() }
        if let i = slots.firstIndex(where: { $0 == nil }) { slots[i] = d; d.slot = i; dunk(d, i) } else { ducks.removeAll { $0 === d }; d.run(.sequence([.fadeOut(withDuration: 0.3), .removeFromParent()])) }
        if score / 25 > before / 25 { run(.sequence([.wait(forDuration: 1.6), .run { [weak self] in self?.disco() }])) }
    }
    private func dunk(_ d: Duck, _ i: Int) {
        let back = i % 2 == 1, col = CGFloat([2, 1, 3, 0, 4][i / 2]), to = P(tubBase.x - 112 + col * 56 + (back ? 26 : 0) - 12, tubBase.y + (back ? 124 : 108)), s: CGFloat = 0.62, z: CGFloat = back ? 112 + col : 122 + col
        toss(d, to: to, height: 210, time: 0.95, spin: -4 * .pi, scale: s, z: z) { [weak self, weak d] in guard let self = self, let d = d else { return }
            d.state = .tub; d.zPosition = z; d.mood = .calm; d.shadow.isHidden = true; d.facing = Bool.random() ? 1 : -1; d.legs.forEach { $0.isHidden = true }; d.wing.zRotation = 0
            Sound.play(Sound.splash, volume: 0.25); self.burst(P(to.x, self.tubBase.y + 150), Tex.drop, [rgb(0xBFEFFF), rgb(0xFFFFFF)], n: 14, r: 90, size: 14)
            let t = Double(rnd(0.9, 1.4)); d.lift.run(.repeatForever(.sequence([.group([.moveBy(x: 0, y: 5, duration: t), .rotate(toAngle: 0.06, duration: t)]), .group([.moveBy(x: 0, y: -5, duration: t), .rotate(toAngle: -0.06, duration: t)])])), withKey: "bob")
            if self.slots.allSatisfy({ $0?.state == .tub }) { self.run(.sequence([.wait(forDuration: 1.2), .run { [weak self] in self?.flood() }])) } }
    }
    private func escape(_ d: Duck, to: CGPoint, height: CGFloat = 260) {
        slots[d.slot] = nil; d.slot = -1; d.lift.removeAction(forKey: "bob"); d.lift.zRotation = 0; d.legs.forEach { $0.isHidden = false }; d.hp = 1; d.mood = .panic
        toss(d, to: to, height: height, time: 1.0, spin: 2 * .pi * (Bool.random() ? 1 : -1), scale: depth(to.y) * d.size) { [weak d] in d?.state = .roam; d?.target = to; d?.stamina = 1; d?.wait = 0.4 }
    }
    func float(_ s: String, at p: CGPoint) {
        let l = SKLabelNode(fontNamed: "ChalkboardSE-Bold"); l.text = s; l.fontSize = 46; l.fontColor = NSColor(cgColor: rgb(0xFFE45C)); l.position = p; l.zPosition = 1800; addChild(l)
        l.run(.sequence([.group([.moveBy(x: 0, y: 90, duration: 0.9), .sequence([.wait(forDuration: 0.5), .fadeOut(withDuration: 0.4)])]), .removeFromParent()]))
    }

    // MARK: Wanted poster

    static let rewards = ["scroll 1 reel", "10k more tokens", "1 free GPU hour", "a 20 min nap", "1 green CI run", "skip 1 email", "5 min of YouTube", "a snooze, no guilt", "an iced coffee", "1 meme break"]
    private var reward = "scroll 1 reel"
    private func newPoster() {
        wanted = loose.filter { $0.kind != .box && $0.hat != wanted }.randomElement()?.hat ?? Hat.random(); reward = Game.rewards.randomElement()!
        poster.texture = Tex.t(posterImage(wanted, reward: reward, caught: false)); posterBusy = false
    }
    private func bust() {
        posterBusy = true; poster.texture = Tex.t(posterImage(wanted, reward: reward, caught: true))
        poster.run(.sequence([.scale(to: 1.15, duration: 0.08), .scale(to: 1, duration: 0.12), .wait(forDuration: 4), .group([.moveBy(x: 0, y: -60, duration: 0.4), .rotate(byAngle: -0.8, duration: 0.4), .fadeOut(withDuration: 0.4)]),
            .run { [weak self] in guard let s = self else { return }; s.poster.position.y += 60; s.poster.zRotation = 0.03; s.newPoster() }, .fadeIn(withDuration: 0.3)]))
    }

    // MARK: Big events

    /// Ten ducks is one too many for the tub.
    func flood() {
        guard !flooding, bathing > 0 else { return }
        flooding = true; Sound.play(Sound.flood, volume: 0.35)
        let h = floor(size.height * 0.5) * 0.86, w: CGFloat = 520
        let wave = SKNode(); wave.zPosition = 1400; wave.position = P(-w, 0)
        for (k, col) in [rgb(0x2BA9D6, 0.55), rgb(0x63CDEE, 0.6), rgb(0xBDEEFB, 0.6)].enumerated() { let p = CGMutablePath(), hh = h * (1 - CGFloat(k) * 0.2), ww = w * (1 - CGFloat(k) * 0.14)
            p.move(to: P(-ww * 1.3, 0)); p.addCurve(to: P(ww * 0.42, hh), control1: P(-ww * 0.5, 0), control2: P(-ww * 0.1, hh)); p.addCurve(to: P(ww * 0.62, hh * 0.62), control1: P(ww * 0.62, hh), control2: P(ww * 0.72, hh * 0.8)); p.addCurve(to: P(ww * 0.75, 0), control1: P(ww * 0.36, hh * 0.6), control2: P(ww * 0.36, hh * 0.2)); p.closeSubpath()
            let s = SKShapeNode(path: p); s.fillColor = NSColor(cgColor: col)!; s.strokeColor = NSColor(cgColor: rgb(0xFFFFFF, k == 0 ? 0.8 : 0.3))!; s.lineWidth = k == 0 ? 7 : 2; s.zPosition = CGFloat(k); wave.addChild(s) }
        addChild(wave)
        wave.run(.sequence([.group([.moveTo(x: size.width + w * 1.4, duration: 2.7), .repeat(.sequence([.scaleY(to: 1.08, duration: 0.22), .scaleY(to: 0.95, duration: 0.22)]), count: 6)]), .removeFromParent()]))
        for (i, d) in slots.compactMap({ $0 }).shuffled().enumerated() { let to = P(size.width * rnd(0.3, 0.95), rnd(yBot, yTop))
            d.run(.sequence([.wait(forDuration: 0.25 + Double(i) * 0.12), .run { [weak self, weak d] in guard let s = self, let d = d else { return }; if i % 3 == 0 { s.say(d, ["FREEDOM!", "cowabunga!", "bath's over!"].randomElement()!) }; s.escape(d, to: to) }])) }
        for d in loose where d.kind != .box { wake(d, quietly: true); let to = clampFloor(P(d.position.x + rnd(120, 420), rnd(yBot, yTop)))
            d.run(.sequence([.wait(forDuration: Double(max(0, d.position.x + 100) / (size.width + 700)) * 2.7), .run { [weak self, weak d] in guard let s = self, let d = d, d.state == .roam else { return }
                s.toss(d, to: to, height: 150, time: 0.9, spin: -2 * .pi, scale: s.depth(to.y) * d.size) { [weak d] in d?.state = .roam; d?.target = to } }])) }
        run(.sequence([.wait(forDuration: 3.4), .run { [weak self] in self?.flooding = false }]))
    }

    /// Every 25 points, and once when the ducks have been left alone for a minute.
    func disco(music: Bool = true) {
        guard !dancing, !flooding else { return }
        dancing = true; for d in loose { wake(d, quietly: true) }; if music { Sound.play(Sound.disco, volume: 0.3) }
        let n = SKNode(); n.zPosition = 1900; addChild(n)
        let dim = SKSpriteNode(color: NSColor(cgColor: rgb(0x1A0838, 0.45))!, size: CGSize(width: size.width, height: size.height)); dim.position = P(size.width / 2, size.height / 2); dim.zPosition = 60 - 1900; n.addChild(dim)
        for i in 0..<7 { let r: CGFloat = 120, s = SKShapeNode(path: ell(0, 0, r, r * 0.42)); s.fillColor = NSColor(hue: CGFloat(i) / 7, saturation: 0.75, brightness: 1, alpha: 0.42); s.strokeColor = .clear; s.zPosition = 300 - 1900; s.position = P(rnd(0, size.width), rnd(yBot, yTop)); n.addChild(s)
            s.run(.repeatForever(.sequence([.move(to: P(rnd(80, size.width - 80), rnd(yBot, yTop)), duration: 1), .move(to: P(rnd(80, size.width - 80), rnd(yBot, yTop)), duration: 1)]))) }
        let ball = SKSpriteNode(texture: Tex.t(render(130, 130) { c in let e = ell(65, 65, 60, 60); c.radial(e, [rgb(0xFFFFFF), rgb(0xA9B4D8), rgb(0x4A4F86)], at: P(48, 84), r: 86); c.saveGState(); c.addPath(e); c.clip()
            for i in 0..<9 { c.stroke({ let p = CGMutablePath(); p.move(to: P(0, CGFloat(i) * 15)); p.addLine(to: P(130, CGFloat(i) * 15)); return p }(), rgb(0x3A3F74, 0.6), 1.5); c.stroke(ell(65, 65, CGFloat(i) * 8, 60), rgb(0x3A3F74, 0.6), 1.5) }
            for i in 0..<14 { c.fill(rr(CGFloat((i * 37) % 110) + 8, CGFloat((i * 53) % 110) + 8, 9, 9, 1), NSColor(hue: CGFloat(i) / 14, saturation: 0.6, brightness: 1, alpha: 0.8).cgColor) }; c.restoreGState() }), size: CGSize(width: 130, height: 130))
        let cord = SKSpriteNode(color: .lightGray, size: CGSize(width: 3, height: 500)); cord.position = P(0, 310); ball.addChild(cord); ball.position = P(size.width * 0.66, size.height + 90); n.addChild(ball)
        let dn = SKAction.moveTo(y: size.height * 0.72, duration: 0.8); dn.timingMode = .easeOut
        ball.run(.sequence([dn, .wait(forDuration: 6.2), .moveTo(y: size.height + 90, duration: 0.7)]))
        poleAct(n); cheer(sound: music)
        run(.sequence([.wait(forDuration: 8), .run { [weak self] in guard let s = self else { return }; s.performer = nil; s.dancing = false; for d in s.loose { d.lift.position.y = 0; d.flip.zRotation = 0 } }])); n.run(.sequence([.wait(forDuration: 7.7), .fadeOut(withDuration: 0.3), .removeFromParent()]))
    }

    private(set) var performer: Duck?
    /// The crowd greets her: a few long quacks and one whistle.
    private func cheer(sound: Bool) {
        quietTimer = 9      // no small talk over the entrance
        for (i, d) in loose.filter({ $0.kind != .box }).shuffled().prefix(4).enumerated() {
            let whistles = i == 1
            d.run(.sequence([.wait(forDuration: [0.4, 1.0, 2.1, 2.7][i]), .run { [weak self, weak d] in guard let s = self, let d = d, d.state == .roam else { return }
                s.say(d, whistles ? "♪ fweet-fweeew! ♪" : ["QUAAACK!", "QUAAAAACK!", "quaaaack!"].randomElement()!, hold: 1.3)
                if sound { Sound.play(whistles ? Sound.whistle : Sound.quaaack, volume: whistles ? 0.45 : 0.32, rate: whistles ? 1 : Float(rnd(0.85, 1.2))) } }]))
        }
    }
    /// The disco's star: spins up the pole, hangs upside down, slides back and takes a bow while the crowd throws bread.
    private func poleAct(_ n: SKNode) {
        let x = size.width * 0.5, base = yTop - 48, top = size.height * 0.60, back: CGFloat = -1900
        let pole = SKSpriteNode(texture: Tex.t(render(12, 100) { c in c.grad(rr(0, 0, 12, 100, 0), [rgb(0x9A6A10), rgb(0xFFF0B0), rgb(0xE5B23A), rgb(0x8A5C0C)], from: P(0, 0), to: P(12, 0)) }), size: CGSize(width: 9, height: size.height - base))
        pole.anchorPoint = P(0.5, 0); pole.position = P(x, base + 14); pole.zPosition = 380 + back; n.addChild(pole)
        let stage = SKSpriteNode(texture: Tex.t(render(260, 70) { c in
            c.oval(130, 24, 126, 22, rgb(0x3A1466)); c.fill(rr(4, 24, 252, 18, 0), rgb(0x3A1466)); c.oval(130, 42, 126, 24, rgb(0xE84FA0)); c.oval(130, 43, 112, 19, rgb(0xFF8CC8))
            for i in 0..<11 { let a = CGFloat.pi * (1 + CGFloat(i) / 10); c.oval(130 + cos(a) * 119, 32 + sin(a) * 20, 5, 5, rgb(0xFFF27A)) } }), size: CGSize(width: 260, height: 70))
        stage.position = P(x, base); stage.zPosition = 370 + back; n.addChild(stage)
        let d = Duck(kind: .plain, hat: .diva); d.size = 1; d.shadow.isHidden = true; d.position = P(x - 50, base + 14); n.addChild(d); performer = d; let sc: CGFloat = 0.95; d.setScale(sc)
        d.run(.customAction(withDuration: 7.6) { [weak d] _, e in guard let d = d else { return }
            func ease(_ a: CGFloat, _ b: CGFloat) -> CGFloat { let u = max(0, min(1, (e - a) / (b - a))); return u * u * (3 - 2 * u) }
            let climb = ease(0.5, 2.8) - ease(4.9, 6.1), upside = ease(2.9, 3.3) - ease(4.6, 5.0), bow = ease(6.4, 6.8), a = 5.2 * min(e, 6.2)     // orbit angle
            let near = sin(a) <= 0
            d.position = P(x + cos(a) * 46, base + 16 + climb * (top - base) + (upside * 105 * sc)); d.zPosition = (near ? 390 : 372) + back
            let s: CGFloat = near ? 1 : -1; d.facing = e > 6.2 ? 1 : s
            d.flip.zRotation = d.facing * (0.32 * climb * (1 - upside) - .pi * upside - 0.45 * bow * sin(min(1, (e - 6.4) / 1.1) * .pi))
            d.phase = e * 9; d.legs[0].zRotation = climb > 0.05 ? 0.9 : 0.5 * sin(d.phase); d.legs[1].zRotation = climb > 0.05 ? -0.7 : -0.5 * sin(d.phase); d.wing.zRotation = -0.6 + 0.4 * sin(d.phase)
        })
        d.run(.sequence([.wait(forDuration: 6.3), .run { [weak self, weak d] in guard let s = self, let d = d else { return }; s.say(d, ["thank you, darlings", "I'm here all week", "ten years of ballet"].randomElement()!, hold: 0.9) }]))
        for i in 0..<14 {      // tips
            let b = SKSpriteNode(texture: Tex.bread, size: CGSize(width: 44, height: 25)), from = P(rnd(80, size.width - 80), yBot), to = P(x + rnd(-105, 105), base + rnd(-14, 16)); b.position = from; b.zPosition = 392 + back; b.alpha = 0; n.addChild(b)
            let spin = rnd(-9, 9), hop = rnd(220, 380)
            b.run(.sequence([.wait(forDuration: 1.6 + Double(i) * 0.36), .fadeIn(withDuration: 0.05), .customAction(withDuration: 0.8) { b, e in let u = e / 0.8; b.position = P(lerp(from.x, to.x, u), lerp(from.y, to.y, u) + hop * 4 * u * (1 - u)); b.zRotation = spin * u }])) }
    }

    /// A goose breaks ducks out of the tub until you see it off.
    func releaseGoose() {
        guard goose == nil, !flooding else { return }
        let g = SKSpriteNode(texture: Tex.goose, size: CGSize(width: 200, height: 220)); g.anchorPoint = P(0.45, 10 / 220); g.xScale = -1; g.position = P(size.width + 120, yTop - 25); g.zPosition = 1000 - g.position.y * 0.5 + 1; addChild(g); goose = g; gooseHP = 3; gooseBusy = false
        let sh = SKSpriteNode(texture: Tex.shadow, size: CGSize(width: 150, height: 30)); sh.zPosition = -1; g.addChild(sh)
        for i in 0..<2 { let l = SKSpriteNode(texture: Tex.leg, size: CGSize(width: 48, height: 42)); l.anchorPoint = P(0.4, 0.9); l.position = P(i == 0 ? 12 : -14, 30); l.zPosition = -0.5; g.addChild(l); let a: CGFloat = i == 0 ? 0.55 : -0.55
            l.run(.repeatForever(.sequence([.rotate(toAngle: a, duration: 0.16), .rotate(toAngle: -a, duration: 0.16)]))) }
        g.run(.repeatForever(.sequence([.rotate(toAngle: 0.05, duration: 0.16), .rotate(toAngle: -0.05, duration: 0.16)])), withKey: "waddle")
        g.run(.sequence([.moveTo(x: tubBase.x + 235, duration: Double(size.width) / 260), .run { [weak self] in self?.gooseRob(3) }]), withKey: "plan")
    }
    private func honk() {
        guard let g = goose else { return }
        g.texture = Tex.gooseHonk; Sound.play(Sound.honk, volume: 0.12)
        let l = SKLabelNode(fontNamed: "ChalkboardSE-Bold"); l.text = "HONK"; l.fontSize = 48; l.position = P(g.position.x + (g.xScale < 0 ? -70 : 70), g.position.y + 215); l.zPosition = 1800; l.zRotation = rnd(-0.2, 0.2); addChild(l)
        l.run(.sequence([.group([.scale(to: 1.4, duration: 0.6), .fadeOut(withDuration: 0.7)]), .removeFromParent()]))
        g.run(.sequence([.wait(forDuration: 0.4), .setTexture(Tex.goose)]))
    }
    private func gooseRob(_ left: Int) {
        guard let g = goose, !gooseBusy else { return }
        let inTub = slots.compactMap { $0 }.filter { $0.state == .tub }
        guard left > 0, let d = inTub.randomElement(), !flooding else { gooseLeave(quick: false); return }
        honk(); say(d, "my hero!"); escape(d, to: P(tubBase.x + rnd(250, 700), rnd(yBot, yTop)))
        g.run(.sequence([.wait(forDuration: 2), .run { [weak self] in self?.gooseRob(left - 1) }]), withKey: "plan")
    }
    private func gooseLeave(quick: Bool) {
        guard let g = goose else { return }
        gooseBusy = true; g.removeAction(forKey: "plan"); g.xScale = 1
        g.run(.sequence([.moveTo(x: size.width + 160, duration: Double((size.width + 160 - g.position.x) / (quick ? 900 : 260))), .removeFromParent()])); let me = g
        run(.sequence([.wait(forDuration: Double((size.width + 160 - g.position.x) / (quick ? 900 : 260))), .run { [weak self] in if self?.goose === me { self?.goose = nil } }]))
    }
    private func hitGoose() {
        guard let g = goose, !gooseBusy else { return }
        gooseHP -= 1; Sound.play(Sound.boing); burst(P(g.position.x, g.position.y + 100), Tex.drop, [rgb(0xFFFFFF)], n: 16, r: 130, size: 16); honk()
        if gooseHP > 0 { g.run(.sequence([.moveBy(x: 34, y: 0, duration: 0.07), .moveBy(x: -34, y: 0, duration: 0.15)])); return }
        score += 3; float("+3", at: P(g.position.x, g.position.y + 150))
        let b = SKSpriteNode(texture: Tex.bread, size: CGSize(width: 70, height: 40)); b.position = g.position; b.zPosition = g.zPosition + 1; addChild(b)
        b.run(.sequence([.moveBy(x: 0, y: 70, duration: 0.2), .moveBy(x: 0, y: -75, duration: 0.25), .wait(forDuration: 4), .fadeOut(withDuration: 0.5), .removeFromParent()]))
        gooseLeave(quick: true)
    }
}
