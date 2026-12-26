// Plays the game offscreen with a scripted cursor, checks the rules and writes screenshots.
import AppKit
import SpriteKit
import Metal

func selfTest(_ dir: URL) {
    setvbuf(stdout, nil, _IOLBF, 0)
    Sound.silentForTest = true
    let size = CGSize(width: 1470, height: 956), dev = MTLCreateSystemDefaultDevice()!, q = dev.makeCommandQueue()!
    let r = SKRenderer(device: dev), g = Game(size: size); g.setUp()
    let bg = SKSpriteNode(texture: Tex.t(roomImage(size: size, hour: 12)), size: size); bg.position = P(size.width / 2, size.height / 2); bg.zPosition = -10; g.addChild(bg)
    var pos = P(735, 800), on = false, now = 100.0, fails = 0
    g.cursor = { (pos, on) }; r.scene = g
    let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: Int(size.width), height: Int(size.height), mipmapped: false); td.usage = [.renderTarget, .shaderRead]; td.storageMode = .shared
    let tex = dev.makeTexture(descriptor: td)!
    func shot(_ name: String) {
        let pd = MTLRenderPassDescriptor(); pd.colorAttachments[0].texture = tex; pd.colorAttachments[0].loadAction = .clear; pd.colorAttachments[0].storeAction = .store
        let cb = q.makeCommandBuffer()!; r.render(withViewport: CGRect(origin: .zero, size: size), commandBuffer: cb, renderPassDescriptor: pd); cb.commit(); cb.waitUntilCompleted()
        let w = tex.width, h = tex.height; var b = [UInt8](repeating: 0, count: w * h * 4); tex.getBytes(&b, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        let c = CGContext(data: &b, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        savePNG(c.makeImage()!, dir.appendingPathComponent(name + ".png"))
    }
    func run(_ s: Double, _ each: () -> Void = {}) { for _ in 0..<Int(s * 60) { now += 1 / 60; each(); r.update(atTime: now) } }
    func check(_ ok: Bool, _ s: String) { print((ok ? "PASS " : "FAIL ") + s); if !ok { fails += 1 } }
    func centre(_ d: Duck) -> CGPoint { P(d.position.x, d.position.y + 52 * d.xScale) }

    run(4); shot("1-calm"); check(g.loose.count == 7, "seven ducks loose at the start")
    // chase one duck at a human speed
    on = true; let prey = g.loose.first { $0.kind == .plain }!; pos = P(prey.position.x - 260, prey.position.y + 40)
    var far: CGFloat = 0; let start = prey.position
    run(1.2) { let c = centre(prey), l = max(1, hypot(c.x - pos.x, c.y - pos.y)), s = min(l, 420 / 60); pos = P(pos.x + (c.x - pos.x) / l * s, pos.y + (c.y - pos.y) / l * s); far = max(far, hypot(prey.position.x - start.x, prey.position.y - start.y)) }
    shot("2-chase"); check(far > 60, "a chased duck runs (\(Int(far)) pt)")
    var t = 0.0, caughtAt = -1.0
    run(15) { t += 1 / 60; guard caughtAt < 0 else { return }; let c = centre(prey), l = max(1, hypot(c.x - pos.x, c.y - pos.y)), s = min(l, 600 / 60); pos = P(pos.x + (c.x - pos.x) / l * s, pos.y + (c.y - pos.y) / l * s); if l < 40 && prey.state == .roam { g.click(pos); if prey.slot >= 0 { caughtAt = t } } }   // another duck may be in the way
    check(caughtAt > 0, String(format: "it can be run down and caught (%.1fs)", caughtAt)); check(prey.state == .tub && g.score > 0, "a caught duck lands in the tub and scores")
    // box and chonk take more than one click
    pos = P(735, 940); on = false
    if let b = g.loose.first(where: { $0.kind == .box }) { let s = g.score; g.click(centre(b)); check(b.kind == .plain && g.score == s, "clicking the box only reveals the duck"); run(0.3); shot("3-box") }
    if let c = g.loose.first(where: { $0.kind == .chonk }) { var n = 0; let need = c.hp; while c.state != .tub && n < 9 { if c.state == .roam { let s = c.slot; g.click(centre(c)); n += 1; if s != c.slot { break } }; run(1) }; check(n >= need && c.hp0 == 3, "the big duck takes three clicks (\(3 - need) before, \(n) now)") }
    // idle: they creep up, then scatter
    run(3); on = true; pos = P(700, 260); run(17); shot("4-gather")
    let near = g.loose.filter { hypot($0.position.x - pos.x, $0.position.y - pos.y) < 240 }.count; check(near >= 3, "ducks creep up on an idle cursor (\(near) close)")
    pos.x += 20; run(0.25); shot("5-scatter"); on = false
    // goose frees ducks
    while g.bathing < 5 { if let d = g.loose.first(where: { _ in true }) { g.click(centre(d)) }; run(0.6) }
    run(2); var b0 = g.bathing; g.releaseGoose(); run(7.4); shot("6-goose"); check(g.bathing < b0, "the goose frees ducks (\(b0) to \(g.bathing))"); check(g.tubCount == g.bathing, "the tub number drops with them (\(g.tubCount))")
    var s0 = g.score; for _ in 0..<3 { if let q = g.goose { g.click(P(q.position.x, q.position.y + 90)) } }; run(4); check(g.goose == nil && g.score == s0 + 3, "three clicks see it off")
    // flood
    var guardN = 0, floodShot = false; b0 = 0
    while !g.flooding && guardN < 200 { if g.bathing < 10, let d = g.loose.randomElement() { g.click(centre(d)) }; b0 = max(b0, g.bathing); if g.bathing == 9 && !floodShot { shot("7-full"); floodShot = true }; run(0.5); guardN += 1 }
    check(g.flooding && b0 == 10, "ten ducks flood the bathroom"); run(1.2); shot("8-flood"); run(4); check(g.bathing == 0 && !g.flooding, "everyone escapes"); check(g.tubCount == 0, "and the tub reads 0"); check(g.loose.count >= 10, "and is loose again (\(g.loose.count))")
    if g.dancing { run(9) }
    g.disco(); run(1.6); shot("9-discoa"); check(g.performer != nil, "the pole act is on"); let y0 = g.performer!.position.y; run(2.2); shot("9-discob"); check(g.performer!.position.y > y0 + 60, "she climbs"); let heard = g.said.suffix(8); check(heard.filter { $0.uppercased().hasPrefix("QUAA") }.count == 3 && heard.filter { $0.contains("fweet") }.count == 1, "three quack, one whistles"); try? Sound.whistle.write(to: dir.appendingPathComponent("whistle.wav")); try? Sound.quaaack.write(to: dir.appendingPathComponent("quaaack.wav")); run(3.0); shot("9-discoc"); run(2.7); check(!g.dancing && g.performer == nil, "disco ends")
    bg.texture = Tex.t(roomImage(size: size, hour: 23)); g.setNight(true); run(0.2); shot("10-night")
    // the thief, with pretend icons
    var at: [String: CGPoint] = [:]; for i in 0..<14 { at["f\(i)"] = P(1395 - CGFloat(i / 7) * 120, 850 - CGFloat(i % 7) * 105) }
    let orig = at; var alarms = 0, moves = 0, offscreen = 0
    g.caper.load = { $0(at.map { ($0.key, $0.value) }) }; g.caper.alarm = { alarms += 1 }; g.caper.restore = { at = orig }
    g.caper.shove = { n, a, b in if a.x != b.x || at[n] != a { offscreen += 1 }; at[n] = b; moves += 1; if b.y < 100 || b.y > size.height - 60 { offscreen += 1 } }
    var waited = 0.0; while g.caper.duck == nil && waited < 1000 { run(1); waited += 1 }
    check(g.caper.duck != nil && waited > 60, "the thief turns up by himself (\(Int(waited)) s)"); check(alarms == 1, "with one alarm")
    let c0 = now; while moves < 3 && now - c0 < 20 { run(0.1) }; check(now - c0 < 8, String(format: "three icons moved within %.1fs of the alarm", now - c0)); shot("11-thief"); run(6); check(moves >= 3 && at != orig, "he moves icons (\(moves))"); check(offscreen == 0, "straight up or down, always on screen")
    // drop him short of the bin: he gets away
    on = true; func thief() -> CGPoint { centre(g.caper.duck!) }
    pos = thief(); g.click(pos); check(!g.caper.holding, "the first grab slips"); on = false; run(1.5); on = true; pos = thief(); g.click(pos); check(g.caper.holding, "the second one holds"); run(0.4); pos = P(600, 300); run(0.4); g.caper.release(g, pos); run(0.3); check(!g.caper.holding && g.caper.duck != nil, "dropped elsewhere, he runs")
    on = false; run(1.5); on = true; pos = thief(); g.click(pos); s0 = g.score
    let mouth = P(g.caper.binSpot(g).x, g.caper.binSpot(g).y + 130); for k in 1...40 { let f = pos; pos = P(f.x + (mouth.x - f.x) * CGFloat(k) / 40, f.y + (mouth.y - f.y) * CGFloat(k) / 40); run(1 / 60) }
    shot("12-carry"); g.caper.release(g, pos); run(1.2); shot("13-binned"); check(at == orig, "binned: every icon is back"); check(g.score == s0 + 10, "plus ten points"); run(8); check(g.caper.duck == nil && !g.caper.active, "and the bin goes away"); on = false
    // left alone for a minute they party, once, until touched again
    func party(within s: Double) -> Double? { let a = now; while now - a < s { run(0.1); if g.dancing { return now - a } }; return nil }
    on = false; if g.dancing { run(9) }; g.click(P(735, 20)); var w = party(within: 90)
    check(w != nil && w! > 55 && w! < 75, "left alone, they start a disco (\(Int(w ?? -1)) s)"); run(9); check(!g.dancing && party(within: 100) == nil, "only once"); g.click(P(735, 20)); w = party(within: 90); check(w != nil, "and again after the next click"); run(9)
    // resting: all nap, the clocks still run, all wake
    run(3); while g.busy { run(1) }; g.nap(); check(g.loose.allSatisfy { $0.asleep || $0.kind == .box }, "they nap to save power"); run(0.3); shot("14-nap")
    g.click(P(735, 20)); var secs = 0; while !g.tick(1) && secs < 200 { secs += 1 }; check(secs <= 60, "events still come due while resting (\(secs) s)")
    g.wakeAll(); check(g.loose.allSatisfy { !$0.asleep }, "and they wake"); run(12)
    s0 = g.score; for d in g.loose { check(d.position.y >= g.yBot - 1 && d.position.y <= g.yTop + 1 && d.position.x > 0 && d.position.x < size.width, "duck on the floor") }
    let hats = render(170 * 6, 175 * 3, scale: 1.2) { c in c.fill(rr(0, 0, 1020, 525, 0), rgb(0x3AA0A4)); for (i, h) in Hat.allCases.enumerated() { c.saveGState(); c.translateBy(x: CGFloat(i % 6) * 170 + 75, y: CGFloat(i / 6) * 175 + 10); drawDuck(c, mood: i % 5 == 4 ? .panic : .calm); drawHat(c, h); c.restoreGState() } }
    savePNG(render(170, 170, scale: 4) { c in c.fill(rr(0, 0, 170, 170, 0), rgb(0x3AA0A4)); c.translateBy(x: 78, y: 10); drawDuck(c, mood: .calm); drawHat(c, .diva) }, dir.appendingPathComponent("diva.png"))
    savePNG(hats, dir.appendingPathComponent("hats.png"))
    let hs = Hat.allCases.filter { $0 != .burglar && $0 != .diva }, rw = Game.rewards
    savePNG(render(150 * 6, 200 * 2, scale: 1.3) { c in for (i, h) in hs.enumerated() { c.draw(posterImage(h, reward: rw[i % rw.count], caught: false), in: CGRect(x: 5 + CGFloat(i % 6) * 150, y: 5 + CGFloat(i / 6) * 200, width: 140, height: 190)) } }, dir.appendingPathComponent("posters.png"))
    print(fails == 0 ? "ALL PASS" : "\(fails) FAILED")
}
