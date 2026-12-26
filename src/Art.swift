// All artwork is drawn in code, except the framed photo in assets/messi.jpg.
import AppKit
import SpriteKit

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: a)
}
func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
func rnd(_ a: CGFloat, _ b: CGFloat) -> CGFloat { CGFloat.random(in: a...b) }

/// Draws in a y-up canvas and returns the bitmap.
func render(_ w: CGFloat, _ h: CGFloat, scale: CGFloat = 2.5, _ draw: (CGContext) -> Void) -> CGImage {
    let c = CGContext(data: nil, width: Int(w * scale), height: Int(h * scale), bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: scale, y: scale)
    let old = NSGraphicsContext.current
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
    draw(c)
    NSGraphicsContext.current = old
    return c.makeImage()!
}

extension CGContext {
    func fill(_ p: CGPath, _ color: CGColor) { addPath(p); setFillColor(color); fillPath() }
    func stroke(_ p: CGPath, _ color: CGColor, _ w: CGFloat) {
        addPath(p); setStrokeColor(color); setLineWidth(w); setLineCap(.round); setLineJoin(.round); strokePath()
    }
    func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: CGColor) {
        setFillColor(color); fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
    }
    func grad(_ p: CGPath, _ colors: [CGColor], from: CGPoint, to: CGPoint) {
        saveGState(); addPath(p); clip()
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors as CFArray, locations: nil)!
        drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        restoreGState()
    }
    func radial(_ p: CGPath, _ colors: [CGColor], at: CGPoint, r: CGFloat) {
        saveGState(); addPath(p); clip()
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors as CFArray, locations: nil)!
        drawRadialGradient(g, startCenter: at, startRadius: 0, endCenter: at, endRadius: r, options: [.drawsAfterEndLocation])
        restoreGState()
    }
}
func poly(_ pts: [CGPoint]) -> CGPath { let p = CGMutablePath(); p.addLines(between: pts); p.closeSubpath(); return p }
func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath {
    CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: min(r, w / 2), cornerHeight: min(r, h / 2), transform: nil)
}
func ell(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry), transform: nil)
}
func comic(_ size: CGFloat) -> NSFont { NSFont(name: "ChalkboardSE-Bold", size: size) ?? .boldSystemFont(ofSize: size) }
func slab(_ size: CGFloat) -> NSFont { NSFont(name: "Rockwell-Bold", size: size) ?? .boldSystemFont(ofSize: size) }
func text(_ s: String, _ font: NSFont, _ color: CGColor, center: CGPoint, maxWidth: CGFloat = .infinity) {
    var f = font
    func a() -> NSAttributedString { NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: NSColor(cgColor: color)!]) }
    while a().size().width > maxWidth && f.pointSize > 5 { f = NSFont(descriptor: f.fontDescriptor, size: f.pointSize - 0.5)! }
    let z = a().size()
    a().draw(at: P(center.x - z.width / 2, center.y - z.height / 2))
}

// MARK: Duck

/// Ducks are drawn on a 160x170 canvas; the point between the feet is at (75, 10).
let duckW: CGFloat = 160, duckH: CGFloat = 170
let duckAnchor = CGPoint(x: 75 / duckW, y: 10 / duckH)

enum Mood { case calm, panic, sleep }

func bodyPath() -> CGPath {
    let p = CGMutablePath()
    p.move(to: P(30, 60))
    p.addCurve(to: P(24, 14), control1: P(54, 50), control2: P(50, 18))
    p.addCurve(to: P(-26, 14), control1: P(10, 11), control2: P(-12, 11))
    p.addCurve(to: P(-60, 66), control1: P(-54, 18), control2: P(-62, 44))
    p.addCurve(to: P(-32, 52), control1: P(-54, 66), control2: P(-46, 53))
    p.addCurve(to: P(4, 62), control1: P(-18, 51), control2: P(-6, 54))
    p.closeSubpath()
    return p
}

func drawDuck(_ c: CGContext, mood: Mood, gold: Bool = false) {
    let hi = gold ? rgb(0xFFF7C2) : rgb(0xFFEE6E), mid = gold ? rgb(0xF2C230) : rgb(0xFFD21F), lo = gold ? rgb(0xA86A00) : rgb(0xF29A00)
    let line = gold ? rgb(0x7A4B00) : rgb(0xC87400)
    let body = bodyPath(), head = ell(20, 82, 27, 26)
    c.stroke(body, line, 4); c.stroke(head, line, 4)
    c.radial(body, [hi, mid, lo], at: P(-4, 50), r: 64)
    c.radial(head, [hi, mid, lo], at: P(14, 94), r: 50)
    // neck blend
    c.saveGState(); c.addPath(body); c.clip(); c.oval(18, 58, 24, 9, gold ? rgb(0xE0A820, 0.55) : rgb(0xFFC517, 0.6)); c.restoreGState()
    // rubber shine
    c.saveGState(); c.translateBy(x: 6, y: 97); c.rotate(by: 0.5); c.oval(0, 0, 9, 4.5, rgb(0xFFFFFF, 0.85)); c.restoreGState()
    c.oval(-34, 44, 5, 3, rgb(0xFFFFFF, 0.6)); c.oval(34, 42, 3, 8, rgb(0xFFFFFF, 0.45))
    // beak
    let beakLine = rgb(0xB23A00)
    if mood == .panic {
        let up = CGMutablePath(); up.move(to: P(40, 86)); up.addCurve(to: P(69, 90), control1: P(52, 96), control2: P(62, 96)); up.addCurve(to: P(40, 78), control1: P(60, 84), control2: P(50, 80)); up.closeSubpath()
        let dn = CGMutablePath(); dn.move(to: P(40, 76)); dn.addCurve(to: P(62, 60), control1: P(48, 72), control2: P(58, 66)); dn.addCurve(to: P(37, 68), control1: P(54, 56), control2: P(42, 58)); dn.closeSubpath()
        c.fill(poly([P(40, 82), P(58, 84), P(54, 66), P(40, 70)]), rgb(0x7A1420))
        c.fill(ell(50, 69, 6, 4), rgb(0xFF7C8A))
        for b in [up, dn] { c.stroke(b, beakLine, 3); c.grad(b, [rgb(0xFF9A3C), rgb(0xF0560E)], from: P(50, 96), to: P(50, 56)) }
    } else {
        let b = CGMutablePath(); b.move(to: P(41, 84)); b.addCurve(to: P(70, 80), control1: P(52, 92), control2: P(62, 86))
        b.addCurve(to: P(40, 68), control1: P(66, 66), control2: P(48, 64)); b.closeSubpath()
        c.stroke(b, beakLine, 3); c.grad(b, [rgb(0xFFA347), rgb(0xF0560E)], from: P(52, 92), to: P(52, 64))
        let s = CGMutablePath(); s.move(to: P(42, 75)); s.addQuadCurve(to: P(67, 79), control: P(55, 69)); c.stroke(s, beakLine, 2)
    }
    // eye
    switch mood {
    case .calm:
        c.oval(29, 90, 5.5, 7.5, rgb(0x1B1320)); c.oval(31, 93, 2, 2.6, rgb(0xFFFFFF))
    case .panic:
        c.oval(28, 92, 11.5, 13, line); c.oval(28, 92, 10, 11.5, rgb(0xFFFFFF)); c.oval(31, 92, 2.8, 3.2, rgb(0x1B1320))
    case .sleep:
        let e = CGMutablePath(); e.move(to: P(22, 90)); e.addQuadCurve(to: P(35, 90), control: P(29, 83)); c.stroke(e, rgb(0x1B1320), 3)
    }
    c.oval(23, 76, 6, 3.5, rgb(0xFF7A4D, 0.4))
}

func duckImage(_ mood: Mood, gold: Bool = false) -> CGImage {
    render(duckW, duckH) { c in c.translateBy(x: 75, y: 10); drawDuck(c, mood: mood, gold: gold) }
}
func wingImage(gold: Bool) -> CGImage {
    render(56, 40) { c in
        let p = CGMutablePath(); p.move(to: P(50, 24)); p.addCurve(to: P(4, 28), control1: P(36, 40), control2: P(18, 34))
        p.addCurve(to: P(50, 24), control1: P(10, 2), control2: P(46, 0)); p.closeSubpath()
        c.stroke(p, gold ? rgb(0x7A4B00) : rgb(0xD98200), 3)
        c.grad(p, gold ? [rgb(0xFFE98A), rgb(0xC98A10)] : [rgb(0xFFE24A), rgb(0xFFB40F)], from: P(28, 36), to: P(28, 4))
    }
}
func legImage() -> CGImage {
    render(30, 28) { c in
        c.stroke({ let p = CGMutablePath(); p.move(to: P(12, 25)); p.addLine(to: P(12, 6)); return p }(), rgb(0xE8620C), 5)
        let f = poly([P(8, 7), P(27, 5), P(22, 1), P(6, 1)]); c.stroke(f, rgb(0xE8620C), 2.5); c.fill(f, rgb(0xFF8A2A))
    }
}

// MARK: Disguises

enum Hat: CaseIterable {
    case none, topHat, shades, moustache, party, cowboy, cone, wizard, crown, shower, viking, santa, burglar, diva
    var suspect: (name: String, crime: String) {
        switch self {
        case .none: return ("AHMED'S INTERN", "Unpaid and unhinged")
        case .topHat: return ("AHMED'S INTERN", "Pre-revenue, post-bread")
        case .shades: return ("AHMED'S INTERN", "Overfitting in public")
        case .moustache: return ("AHMED'S INTERN", "Reject. No reason given")
        case .party: return ("AHMED'S INTERN", "Probed the leaderboard")
        case .cowboy: return ("AHMED'S INTERN", "Rewrote the tub in Rust")
        case .cone: return ("AHMED'S INTERN", "Compile timed out")
        case .wizard: return ("AHMED'S INTERN", "Vibe coding in prod")
        case .crown: return ("AHMED'S INTERN", "Hogging the cluster")
        case .shower: return ("AHMED'S INTERN", "Undefined citation")
        case .viking: return ("AHMED'S INTERN", "Applied 457 times")
        case .santa: return ("AHMED'S INTERN", "Due tonight, 11:59")
        case .diva: return ("LA DUCHESS", "Stealing the show")
        case .burglar: return ("THE MALLARD", "Moving your stuff")
        }
    }
    static func random() -> Hat {
        // In December one duck in four gets into the spirit.
        let dec = Calendar.current.component(.month, from: Date()) == 12
        if dec && Int.random(in: 0..<4) == 0 { return .santa }
        return allCases.filter { $0 != .santa && $0 != .burglar && $0 != .diva }.randomElement()!
    }
}

func drawHat(_ c: CGContext, _ h: Hat) {
    let ink = rgb(0x2A1B2E)
    switch h {
    case .none: break
    case .diva:
        for (i, a) in [-0.95, -0.6, -0.25, 0.1, 0.45].enumerated() as EnumeratedSequence<[CGFloat]> {     // plume
            c.saveGState(); c.translateBy(x: 14, y: 102); c.rotate(by: -a)
            let f = CGMutablePath(); f.move(to: P(0, 0)); f.addCurve(to: P(0, 48), control1: P(-13, 14), control2: P(-12, 42)); f.addCurve(to: P(0, 0), control1: P(12, 42), control2: P(13, 14)); f.closeSubpath()
            c.stroke(f, rgb(0xB01668), 2); c.grad(f, i % 2 == 0 ? [rgb(0xFFB3DC), rgb(0xF0439A)] : [rgb(0xFFE0F2), rgb(0xFF7DBE)], from: P(0, 48), to: P(0, 0))
            c.stroke({ let p = CGMutablePath(); p.move(to: P(0, 6)); p.addLine(to: P(0, 38)); return p }(), rgb(0xFFFFFF, 0.6), 1.5); c.restoreGState() }
        let band = CGMutablePath(); band.move(to: P(-5, 97)); band.addQuadCurve(to: P(40, 101), control: P(16, 114)); c.stroke(band, rgb(0x9A6200), 8); c.stroke(band, rgb(0xFFD75E), 5.5)
        c.stroke(ell(19, 108, 5, 6), rgb(0x9A6200), 2); c.fill(ell(19, 108, 5, 6), rgb(0x35D0E8)); c.oval(17.5, 110, 1.6, 2, rgb(0xFFFFFF))
        let lid = CGMutablePath(); lid.move(to: P(21, 92)); lid.addQuadCurve(to: P(37, 93), control: P(29, 105)); lid.addQuadCurve(to: P(21, 92), control: P(29, 98)); lid.closeSubpath(); c.fill(lid, rgb(0xB05CE0))
        for (a, b) in [(P(23, 96), P(17, 102)), (P(28, 99), P(25, 107)), (P(33, 98), P(34, 107)), (P(36, 95), P(42, 102))] { c.stroke({ let p = CGMutablePath(); p.move(to: a); p.addLine(to: b); return p }(), rgb(0x1B1320), 2.6) }
        c.oval(20, 77, 7, 4.5, rgb(0xFF4F8B, 0.55)); c.oval(33, 80, 1.5, 1.5, rgb(0x4A1A12))      // blush, beauty mark
        let lips = CGMutablePath(); lips.move(to: P(42, 76)); lips.addQuadCurve(to: P(69, 80), control: P(56, 78)); lips.addQuadCurve(to: P(42, 69), control: P(58, 62)); lips.closeSubpath()
        c.fill(lips, rgb(0xD8123F)); c.stroke({ let p = CGMutablePath(); p.move(to: P(42, 76)); p.addQuadCurve(to: P(69, 80), control: P(56, 78)); return p }(), rgb(0x8A0A28), 1.6); c.oval(56, 72, 5, 1.5, rgb(0xFFFFFF, 0.55))
        for (k, col) in [rgb(0xD9348A), rgb(0xFF8CC8)].enumerated() {      // feather boa
            for i in 0..<11 { let u = CGFloat(i) / 10, r: CGFloat = (k == 0 ? 9 : 6.5) + CGFloat(i % 3); c.oval(lerp(-10, 42, u), 60 - 9 * sin(u * .pi), r, r, col) }
            for i in 0..<5 { let r: CGFloat = (k == 0 ? 8 : 5.5) + CGFloat(i % 2); c.oval(38 + 3 * sin(CGFloat(i)), 52 - CGFloat(i) * 8, r, r, col) } }
    case .burglar:
        c.saveGState(); c.addPath(bodyPath()); c.clip()      // striped jumper
        for i in 0..<6 { c.fill(rr(-70, CGFloat(12 + i * 11), 130, 5.5, 0), ink) }; c.restoreGState()
        c.saveGState(); c.addPath(ell(20, 82, 28, 27)); c.clip()
        c.fill(rr(-12, 82, 64, 17, 0), ink); c.fill(rr(-12, 99, 64, 14, 0), rgb(0x3B3F52)); c.restoreGState()
        c.fill(rr(-9, 97, 58, 8, 4), rgb(0x555B73))          // beanie cuff
        c.oval(30, 90, 7, 6, rgb(0xFFFFFF)); c.oval(33, 90, 3, 3.6, rgb(0x1B1320))
        c.fill(poly([P(-6, 90), P(-26, 98), P(-22, 88), P(-28, 80)]), ink)   // mask knot
    case .topHat:
        c.fill(rr(-2, 104, 40, 36, 4), ink); c.fill(rr(-12, 101, 60, 7, 3.5), rgb(0x3D2A44)); c.fill(rr(-2, 109, 40, 8, 0), rgb(0xD8344F))
        c.fill(rr(3, 119, 4, 17, 2), rgb(0xFFFFFF, 0.25))
    case .shades:
        c.stroke({ let p = CGMutablePath(); p.move(to: P(-4, 91)); p.addLine(to: P(44, 94)); return p }(), ink, 4)
        c.fill(rr(15, 82, 17, 14, 5), ink); c.fill(rr(35, 83, 13, 13, 5), ink)
        c.stroke({ let p = CGMutablePath(); p.move(to: P(19, 86)); p.addLine(to: P(26, 93)); return p }(), rgb(0xFFFFFF, 0.6), 2.5)
    case .moustache:
        let p = CGMutablePath(); p.move(to: P(46, 80)); p.addCurve(to: P(18, 78), control1: P(38, 88), control2: P(28, 66))
        p.addCurve(to: P(46, 72), control1: P(22, 58), control2: P(42, 60)); p.addCurve(to: P(76, 76), control1: P(56, 58), control2: P(74, 60))
        p.addCurve(to: P(46, 80), control1: P(66, 66), control2: P(56, 88)); c.fill(p, rgb(0x4A2A18))
        c.stroke(ell(30, 91, 10, 10), ink, 3)
    case .party:
        let t = poly([P(0, 103), P(38, 103), P(22, 146)]); c.grad(t, [rgb(0xFF5FA2), rgb(0x8A4DFF)], from: P(0, 103), to: P(38, 146))
        c.saveGState(); c.addPath(t); c.clip(); for (x, y) in [(10, 110), (24, 108), (18, 122), (30, 116), (23, 134)] { c.oval(CGFloat(x), CGFloat(y), 3.2, 3.2, rgb(0xFFF27A)) }; c.restoreGState()
        for (x, y) in [(22, 148), (17, 145), (27, 145), (22, 143)] { c.oval(CGFloat(x), CGFloat(y), 5, 5, rgb(0x5FF0E0)) }
    case .cowboy:
        let b = CGMutablePath(); b.move(to: P(-22, 112)); b.addQuadCurve(to: P(60, 112), control: P(19, 92)); b.addQuadCurve(to: P(-22, 112), control: P(19, 84)); b.closeSubpath()
        let t = CGMutablePath(); t.move(to: P(0, 101)); t.addCurve(to: P(14, 130), control1: P(0, 120), control2: P(4, 134)); t.addQuadCurve(to: P(24, 130), control: P(19, 124)); t.addCurve(to: P(38, 101), control1: P(34, 134), control2: P(38, 120)); t.closeSubpath()
        c.grad(t, [rgb(0xB06B35), rgb(0x7A4420)], from: P(19, 132), to: P(19, 100)); c.fill(rr(1, 103, 37, 6, 0), rgb(0x3A1E0E)); c.stroke(b, rgb(0x6A3817), 2); c.fill(b, rgb(0x9A5A2B))
    case .cone:
        let t = poly([P(2, 106), P(36, 106), P(23, 148), P(15, 148)]); c.fill(t, rgb(0xFF6A1F))
        c.saveGState(); c.addPath(t); c.clip(); c.fill(rr(0, 115, 40, 8, 0), rgb(0xFFFFFF)); c.fill(rr(0, 131, 40, 6, 0), rgb(0xFFFFFF)); c.restoreGState()
        c.fill(rr(-6, 101, 50, 7, 2), rgb(0xD94E0B))
    case .wizard:
        let t = CGMutablePath(); t.move(to: P(-2, 104)); t.addQuadCurve(to: P(10, 152), control: P(14, 124)); t.addQuadCurve(to: P(40, 104), control: P(32, 130)); t.closeSubpath()
        c.grad(t, [rgb(0x7B5BFF), rgb(0x2E1F8A)], from: P(10, 150), to: P(30, 100)); c.fill(ell(19, 104, 33, 6), rgb(0x3B2AA3))
        for (x, y, r) in [(12, 116, 6), (26, 112, 5), (17, 132, 4.5)] as [(CGFloat, CGFloat, CGFloat)] { c.fill(star(x, y, r), rgb(0xFFE45C)) }
        // beard
        let b = CGMutablePath(); b.move(to: P(26, 66)); b.addQuadCurve(to: P(48, 26), control: P(28, 40)); b.addQuadCurve(to: P(56, 66), control: P(62, 48)); b.closeSubpath(); c.fill(b, rgb(0xF4F4FA)); c.stroke(b, rgb(0xC9C9DA), 1.5)
    case .crown:
        let t = poly([P(-3, 102), P(41, 102), P(46, 128), P(32, 115), P(19, 132), P(6, 115), P(-8, 128)])
        c.stroke(t, rgb(0x9A6200), 3); c.grad(t, [rgb(0xFFF0A0), rgb(0xF0A818)], from: P(19, 130), to: P(19, 100))
        c.oval(6, 108, 3.5, 3.5, rgb(0xE8344F)); c.oval(19, 108, 3.5, 3.5, rgb(0x2FA8FF)); c.oval(32, 108, 3.5, 3.5, rgb(0x35C46A))
    case .shower:
        let t = CGMutablePath(); t.move(to: P(-12, 92)); t.addCurve(to: P(48, 100), control1: P(-16, 130), control2: P(44, 134)); t.addQuadCurve(to: P(-12, 92), control: P(16, 104)); t.closeSubpath()
        c.fill(t, rgb(0x8FDDF5, 0.92)); c.saveGState(); c.addPath(t); c.clip()
        for i in 0..<9 { c.oval(CGFloat(-6 + (i * 17) % 54), CGFloat(102 + (i * 11) % 20), 3, 3, rgb(0xFFFFFF, 0.8)) }; c.restoreGState()
        for i in 0..<9 { let u = CGFloat(i) / 8; c.oval(lerp(-12, 48, u), lerp(92, 100, u) + 5 * sin(u * .pi), 5, 4.5, rgb(0xE9FAFF)) }
    case .viking:
        let d = CGMutablePath(); d.move(to: P(-8, 100)); d.addCurve(to: P(46, 100), control1: P(-6, 134), control2: P(44, 134)); d.closeSubpath()
        for s: CGFloat in [-1, 1] { let h = CGMutablePath(); let x = 19 + s * 24; h.move(to: P(x, 106)); h.addQuadCurve(to: P(x + s * 16, 142), control: P(x + s * 24, 114)); h.addQuadCurve(to: P(x - s * 4, 118), control: P(x + s * 8, 122)); h.closeSubpath(); c.stroke(h, rgb(0xB9A57A), 2); c.fill(h, rgb(0xFFF3D6)) }
        c.grad(d, [rgb(0xD5DCE6), rgb(0x7E8CA0)], from: P(10, 126), to: P(30, 100)); c.fill(rr(-10, 98, 58, 7, 3), rgb(0xA8752B))
        for x in [0, 19, 38] { c.oval(CGFloat(x), 101.5, 2, 2, rgb(0xFFE08A)) }
    case .santa:
        let t = CGMutablePath(); t.move(to: P(-4, 104)); t.addCurve(to: P(-22, 122), control1: P(4, 150), control2: P(-14, 148)); t.addQuadCurve(to: P(42, 104), control: P(38, 160)); t.closeSubpath()
        c.fill(t, rgb(0xE02F3F)); c.oval(-22, 119, 8, 8, rgb(0xFFFFFF)); c.fill(rr(-10, 98, 58, 11, 5.5), rgb(0xFFFFFF))
    }
}
func star(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath {
    poly((0..<10).map { i in let a = CGFloat(i) * .pi / 5 + .pi / 2, q = i % 2 == 0 ? r : r * 0.45; return P(x + cos(a) * q, y + sin(a) * q) })
}
func hatImage(_ h: Hat) -> CGImage { render(duckW, duckH) { c in c.translateBy(x: 75, y: 10); drawHat(c, h) } }

// MARK: Props

func boxImage() -> CGImage {
    render(duckW, duckH) { c in
        c.translateBy(x: 75, y: 10)
        let b = rr(-58, 6, 122, 96, 3); c.stroke(b, rgb(0x7A5230), 3); c.grad(b, [rgb(0xD9A871), rgb(0xBC8650)], from: P(0, 102), to: P(0, 6))
        c.fill(rr(-6, 6, 18, 96, 0), rgb(0xE9C99A, 0.7))
        c.fill(rr(-34, 72, 20, 9, 4), rgb(0x2A1B12)); c.fill(rr(24, 72, 20, 9, 4), rgb(0x2A1B12))
        for x: CGFloat in [-24, 34] { c.oval(x, 76, 3.4, 3.4, rgb(0xFFFFFF)); c.oval(x + 1, 76, 1.6, 1.6, rgb(0x000000)) }
        text("NOT A DUCK", comic(17), rgb(0x3A2412), center: P(3, 42))
        c.stroke({ let p = CGMutablePath(); p.move(to: P(-36, 30)); p.addLine(to: P(42, 32)); return p }(), rgb(0x3A2412), 2)
    }
}
func boardImage() -> CGImage {
    render(140, 30) { c in
        c.stroke({ let p = CGMutablePath(); p.move(to: P(8, 22)); p.addQuadCurve(to: P(22, 16), control: P(14, 16)); p.addLine(to: P(118, 16)); p.addQuadCurve(to: P(132, 22), control: P(126, 16)); return p }(), rgb(0xE8344F), 7)
        for x: CGFloat in [36, 104] { c.oval(x, 7, 7, 7, rgb(0x2A1B2E)); c.oval(x, 7, 3, 3, rgb(0xEDEDF5)) }
    }
}
func breadImage() -> CGImage {
    render(70, 40) { c in
        let p = rr(3, 4, 64, 30, 15); c.stroke(p, rgb(0x8A4F1D), 3); c.grad(p, [rgb(0xEBAE62), rgb(0xBD7430)], from: P(0, 36), to: P(0, 4))
        for x: CGFloat in [20, 34, 48] { c.stroke({ let q = CGMutablePath(); q.move(to: P(x - 3, 14)); q.addLine(to: P(x + 5, 28)); return q }(), rgb(0xFFE2AE), 4) }
    }
}
/// Goose: 200x220 canvas, feet at (90, 10).
func gooseImage(honk: Bool) -> CGImage {
    render(200, 220) { c in
        c.translateBy(x: 90, y: 10)
        let ln = rgb(0x8C94A8)
        let body = CGMutablePath(); body.move(to: P(44, 70)); body.addCurve(to: P(10, 20), control1: P(60, 40), control2: P(36, 20)); body.addCurve(to: P(-78, 78), control1: P(-36, 18), control2: P(-60, 44)); body.addCurve(to: P(44, 70), control1: P(-44, 74), control2: P(10, 96)); body.closeSubpath()
        let neck = CGMutablePath(); neck.move(to: P(30, 66)); neck.addCurve(to: P(42, 172), control1: P(66, 100), control2: P(20, 130))
        let head = ell(50, 176, 19, 16)
        c.stroke(body, ln, 5); c.stroke(neck, ln, 27); c.stroke(head, ln, 5)
        c.fill(body, rgb(0xFFFFFF)); c.stroke(neck, rgb(0xFFFFFF), 23); c.fill(head, rgb(0xFFFFFF))
        let w = CGMutablePath(); w.move(to: P(20, 70)); w.addCurve(to: P(-56, 66), control1: P(-6, 82), control2: P(-36, 74)); w.addCurve(to: P(20, 70), control1: P(-40, 34), control2: P(14, 34)); w.closeSubpath()
        c.fill(w, rgb(0xE3E8F2)); c.stroke(w, rgb(0xB9C1D2), 2)
        if honk {
            c.fill(poly([P(62, 184), P(98, 194), P(66, 176)]), rgb(0xFF8A2A)); c.fill(poly([P(62, 172), P(92, 158), P(60, 164)]), rgb(0xF0560E)); c.fill(poly([P(64, 178), P(84, 176), P(62, 168)]), rgb(0x9A1F2E))
        } else { c.fill(poly([P(64, 186), P(96, 172), P(64, 166)]), rgb(0xFF8A2A)) }
        c.oval(56, 181, 3.6, 4.4, rgb(0x1B1320))
        c.stroke({ let p = CGMutablePath(); p.move(to: P(48, 192)); p.addLine(to: P(64, 186)); return p }(), rgb(0x1B1320), 3.5) // angry brow
        let bow = rgb(0xE02F3F); c.fill(poly([P(40, 132), P(22, 144), P(24, 120)]), bow); c.fill(poly([P(40, 132), P(58, 144), P(56, 120)]), bow); c.oval(40, 132, 5, 5, rgb(0xA81A2A))
    }
}

// Tub: 400x240 canvas, bottom centre at (200, 5). Ducks sit between back and front.
let tubW: CGFloat = 400, tubH: CGFloat = 240
func tubBack(_ c: CGContext) {
    c.translateBy(x: 200, y: 5)
    c.oval(0, 6, 175, 13, rgb(0x0C3A44, 0.35))
    c.oval(0, 150, 172, 26, rgb(0xD5DDE8)); c.oval(0, 148, 160, 21, rgb(0x9FB2C6)); c.oval(0, 142, 156, 18, rgb(0x54C3E8))
}
func tubFront(_ c: CGContext) {
    c.translateBy(x: 200, y: 5)
    let gold = rgb(0xE5B23A)
    for s: CGFloat in [-1, 1] { let f = CGMutablePath(); f.move(to: P(s * 88, 42)); f.addQuadCurve(to: P(s * 128, 4), control: P(s * 130, 34)); f.addLine(to: P(s * 104, 4)); f.addQuadCurve(to: P(s * 72, 34), control: P(s * 102, 20)); f.closeSubpath(); c.stroke(f, rgb(0x9A6A10), 2); c.fill(f, gold) }
    let b = CGMutablePath(); b.move(to: P(-172, 150))
    b.addCurve(to: P(172, 150), control1: P(-120, 118), control2: P(120, 118))
    b.addCurve(to: P(100, 32), control1: P(166, 80), control2: P(150, 36)); b.addCurve(to: P(-100, 32), control1: P(40, 26), control2: P(-40, 26)); b.addCurve(to: P(-172, 150), control1: P(-150, 36), control2: P(-166, 80)); b.closeSubpath()
    c.grad(b, [rgb(0xFFFFFF), rgb(0xF1F4FA), rgb(0xBFCADB)], from: P(-30, 140), to: P(20, 26))
    let rim = CGMutablePath(); rim.move(to: P(-172, 151)); rim.addCurve(to: P(172, 151), control1: P(-120, 119), control2: P(120, 119))
    c.stroke(rim, rgb(0xAFBBCD), 13); c.stroke(rim, rgb(0xFFFFFF), 10)
    c.saveGState(); c.translateBy(x: -118, y: 84); c.rotate(by: 0.3); c.oval(0, 0, 7, 28, rgb(0xFFFFFF, 0.9)); c.restoreGState()
    var g = SystemRandomNumberGenerator()
    for i in 0..<17 { // foam
        let u = CGFloat(i) / 16, x = lerp(-146, 146, u), y = 151 - 24 * sin(u * .pi) + 6, r = CGFloat.random(in: 8...15, using: &g)
        c.oval(x, y, r, r, rgb(0xDDF3FC)); c.oval(x - 1, y + 1.5, r - 2, r - 2, rgb(0xFFFFFF)) }
}
// Toilet: 150x230, bottom centre at (75, 5).
func toiletBack(_ c: CGContext) {
    c.translateBy(x: 75, y: 5); let ln = rgb(0xAFBBCD)
    c.oval(0, 5, 52, 9, rgb(0x0C3A44, 0.35))
    let tank = rr(-48, 96, 96, 84, 9); c.stroke(tank, ln, 3); c.grad(tank, [rgb(0xFFFFFF), rgb(0xD9E1EC)], from: P(-20, 180), to: P(30, 96))
    let lid = rr(-54, 176, 108, 13, 6); c.stroke(lid, ln, 3); c.fill(lid, rgb(0xFFFFFF)); c.fill(rr(-38, 160, 18, 6, 3), rgb(0xE5B23A))
    let up = rr(-38, 88, 76, 70, 34); c.stroke(up, ln, 3); c.fill(up, rgb(0xF4F7FB))
    c.oval(0, 88, 50, 16, ln); c.oval(0, 88, 48, 14.5, rgb(0xFFFFFF)); c.oval(0, 87, 36, 9.5, rgb(0x54B9DC))
}
func toiletFront(_ c: CGContext) {
    c.translateBy(x: 75, y: 5); let ln = rgb(0xAFBBCD)
    let b = CGMutablePath(); b.move(to: P(-49, 87)); b.addCurve(to: P(49, 87), control1: P(-40, 68), control2: P(40, 68)); b.addCurve(to: P(24, 34), control1: P(48, 58), control2: P(26, 52)); b.addLine(to: P(32, 4)); b.addLine(to: P(-32, 4)); b.addLine(to: P(-24, 34)); b.addCurve(to: P(-49, 87), control1: P(-26, 52), control2: P(-48, 58)); b.closeSubpath()
    c.stroke(b, ln, 3); c.grad(b, [rgb(0xFFFFFF), rgb(0xCBD5E3)], from: P(-20, 80), to: P(30, 10))
}
// Trash bin: 150x190, bottom centre at (75, 5).
func binBack(_ c: CGContext) {
    c.translateBy(x: 75, y: 5); c.oval(0, 5, 58, 9, rgb(0x0C3A44, 0.35)); c.oval(0, 120, 54, 13, rgb(0x5C667C)); c.oval(0, 118, 48, 10, rgb(0x20242F))
}
func binFront(_ c: CGContext) {
    c.translateBy(x: 75, y: 5)
    let b = CGMutablePath(); b.move(to: P(-54, 120)); b.addCurve(to: P(54, 120), control1: P(-40, 103), control2: P(40, 103)); b.addLine(to: P(43, 10)); b.addQuadCurve(to: P(-43, 10), control: P(0, -4)); b.closeSubpath()
    c.stroke(b, rgb(0x5C667C), 3); c.grad(b, [rgb(0x8E9AB2), rgb(0xDCE3EF), rgb(0x7E8AA3)], from: P(-54, 60), to: P(54, 60))
    for x: CGFloat in [-32, -16, 0, 16, 32] { c.stroke({ let p = CGMutablePath(); p.move(to: P(x * 1.1, 98)); p.addLine(to: P(x * 0.92, 16)); return p }(), rgb(0x5C667C, 0.45), 4) }
    c.fill(rr(-31, 44, 62, 30, 6), rgb(0xFFF4EC)); text("DUCK JAIL", comic(13), rgb(0xD01F2F), center: P(0, 59), maxWidth: 58)
}
func binLid() -> CGImage {
    render(130, 40) { c in let p = CGMutablePath(); p.move(to: P(6, 8)); p.addCurve(to: P(124, 8), control1: P(20, 40), control2: P(110, 40)); p.closeSubpath(); c.fill(rr(52, 26, 26, 11, 5), rgb(0x5C667C)); c.stroke(p, rgb(0x5C667C), 3); c.grad(p, [rgb(0xDCE3EF), rgb(0x8E9AB2)], from: P(40, 34), to: P(90, 6)); c.fill(rr(3, 3, 124, 8, 4), rgb(0x6C7790)) }
}
/// Framed portrait of Claude Code's little pixel mascot, crossed out. 160x160.
func bannedPortrait(_ c: CGContext) {
    c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -5), blur: 10, color: rgb(0x5A1530, 0.5)); c.fill(rr(6, 6, 148, 148, 5), rgb(0xB98A22)); c.restoreGState()
    c.grad(rr(6, 6, 148, 148, 5), [rgb(0xF6D67E), rgb(0xB98A22)], from: P(20, 154), to: P(140, 6)); c.fill(rr(16, 16, 128, 128, 2), rgb(0x8A6414)); c.fill(rr(18, 18, 124, 124, 1), rgb(0xFAF3E8))
    let u: CGFloat = 7.4, ox = 80 - 7 * u, oy: CGFloat = 55, clay = rgb(0xD97757)
    func px(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ k: CGColor) { c.fill(CGPath(rect: CGRect(x: ox + x * u, y: oy + y * u, width: w * u, height: h * u), transform: nil), k) }
    px(2, 1.9, 10, 6.1, clay); px(0, 3.9, 14, 2, clay)
    for x: CGFloat in [3, 5, 8, 10] { px(x, 0, 1, 2, clay) }
    for x: CGFloat in [4, 9] { px(x, 5, 1, 1.6, rgb(0x1B1320)) }
    text("CLAUDE CODE", slab(13), rgb(0x4A2A12), center: P(80, 33), maxWidth: 112)
    for (a, b) in [(P(30, 50), P(130, 136)), (P(30, 136), P(130, 50))] {
        let p = CGMutablePath(); p.move(to: a); p.addQuadCurve(to: b, control: P(81, 91)); c.stroke(p, rgb(0x8F0F1C, 0.5), 10.5); c.stroke(p, rgb(0xE0202F), 7.5) }
}
/// The alarm that drops down over other windows.
func alarmImage() -> CGImage {
    render(560, 120) { c in
        let b = rr(8, 8, 544, 104, 20); c.fill(b, rgb(0xD01F2F)); c.saveGState(); c.addPath(b); c.clip()
        for i in -1..<30 { for y: CGFloat in [8, 98] { let x = CGFloat(i) * 28; c.fill(poly([P(x, y), P(x + 14, y), P(x + 28, y + 14), P(x + 14, y + 14)]), rgb(0xFFD21F)) } }
        c.translateBy(x: 78, y: 22); c.scaleBy(x: 0.62, y: 0.62); drawDuck(c, mood: .calm); drawHat(c, .burglar); c.restoreGState()
        text("THIEF DUCK!", slab(38), rgb(0xFFFFFF), center: P(330, 72), maxWidth: 380); text("He's moving your icons. Put him in the bin!", comic(17), rgb(0xFFE9C9), center: P(330, 38), maxWidth: 390)
    }
}
func posterImage(_ h: Hat, reward: String, caught: Bool) -> CGImage {
    render(140, 190, scale: 3) { c in
        let p = poly([P(4, 6), P(40, 3), P(90, 6), P(136, 4), P(137, 90), P(135, 186), P(70, 184), P(5, 187), P(3, 100)])
        c.saveGState(); c.setShadow(offset: CGSize(width: 2, height: -4), blur: 8, color: rgb(0x000000, 0.4)); c.fill(p, rgb(0xF2DDAE)); c.restoreGState()
        c.grad(p, [rgb(0xF8E8C2), rgb(0xE2C487)], from: P(20, 186), to: P(120, 4))
        let ink = rgb(0x4A2A12)
        text("WANTED", slab(27), ink, center: P(70, 167), maxWidth: 122)
        c.fill(rr(22, 72, 96, 80, 2), rgb(0xCDE7E4)); c.stroke(rr(22, 72, 96, 80, 2), ink, 2)
        c.saveGState(); c.addPath(rr(22, 72, 96, 80, 2)); c.clip(); c.translateBy(x: 60, y: 62); c.scaleBy(x: 0.6, y: 0.6); drawDuck(c, mood: .calm); drawHat(c, h); c.restoreGState()
        text(h.suspect.name, slab(15), ink, center: P(70, 59), maxWidth: 122)
        text(h.suspect.crime, comic(11), rgb(0x7A3A1A), center: P(70, 41), maxWidth: 122)
        text("Reward: " + reward, comic(11), ink, center: P(70, 22), maxWidth: 122)
        c.oval(70, 180, 4, 4, rgb(0xE02F3F))
        if caught { c.translateBy(x: 70, y: 106); c.rotate(by: 0.3); c.stroke(rr(-58, -16, 116, 32, 5), rgb(0xD01F2F), 4); text("BUSTED", slab(25), rgb(0xD01F2F), center: P(0, 0), maxWidth: 104) }
    }
}

// MARK: Room

/// The bathroom. The window shows the sky for the given hour, and the room dims at night.
func roomImage(size: CGSize, hour: Int, scale: CGFloat = 2, withProps: Bool = false) -> CGImage {
    let w = size.width, h = size.height, ft = floor(h * 0.5)
    let night = hour >= 20 || hour < 6, dusk = !night && (hour >= 17 || hour < 8)
    return render(w, h, scale: scale) { c in
        // wall tiles
        c.grad(rr(0, ft, w, h - ft, 0), [rgb(0xD9778C), rgb(0xE88F9E)], from: P(0, h), to: P(0, ft))
        let t: CGFloat = 62; var row = 0, y = ft + 18
        while y < h { var x: CGFloat = 0, col = 0
            while x < w { let v = (row * 7 + col * 13 + row * col * 3) % 9
                c.fill(rr(x + 1.5, y + 1.5, t - 3, t - 3, 5), v == 0 ? rgb(0xFFFFFF, 0.14) : v == 4 ? rgb(0x7A1F3D, 0.08) : rgb(0xFFFFFF, 0.05))
                c.stroke({ let p = CGMutablePath(); p.move(to: P(x + 9, y + t - 7)); p.addLine(to: P(x + 24, y + t - 7)); return p }(), rgb(0xFFFFFF, 0.25), 2)
                x += t; col += 1 }
            y += t; row += 1 }
        // floor, checkerboard in perspective
        c.grad(rr(0, 0, w, ft, 0), [rgb(0x23808A), rgb(0x36A3A6)], from: P(0, ft), to: P(0, 0))
        let vp = P(w / 2, ft + h * 0.42), rows = 9
        func fy(_ i: Int) -> CGFloat { let z = 1 + CGFloat(i) * 0.24; return vp.y - vp.y / z }     // i = 0 is the front edge
        for i in 0..<rows { let y0 = min(fy(i), ft), y1 = min(fy(i + 1), ft); if y0 >= ft { break }
            for j in -14..<14 where (i + j) % 2 == 0 {
                func fx(_ k: Int, _ y: CGFloat) -> CGFloat { vp.x + CGFloat(k) * 150 * (vp.y - y) / vp.y }
                c.fill(poly([P(fx(j, y0), y0), P(fx(j + 1, y0), y0), P(fx(j + 1, y1), y1), P(fx(j, y1), y1)]), rgb(0xBFF0E6, 0.26)) } }
        c.grad(rr(0, ft - 34, w, 34, 0), [rgb(0x0C3A44, 0.4), rgb(0x0C3A44, 0)], from: P(0, ft), to: P(0, ft - 34))
        c.fill(rr(0, ft - 3, w, 22, 0), rgb(0xFFF4EC)); c.fill(rr(0, ft - 3, w, 4, 0), rgb(0xD9BFC0)); c.fill(rr(0, ft + 14, w, 2, 0), rgb(0xE6CFCB))
        // round window
        let wx = w * 0.625, wy = h * 0.755, r = h * 0.115, glass = ell(wx, wy, r, r)
        c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -6), blur: 14, color: rgb(0x5A1530, 0.5)); c.fill(ell(wx, wy, r + 13, r + 13), rgb(0xFFF4EC)); c.restoreGState()
        c.stroke(ell(wx, wy, r + 4, r + 4), rgb(0xD9BFC0), 3)
        c.grad(glass, night ? [rgb(0x0B1440), rgb(0x3A3F8F)] : dusk ? [rgb(0x5A6BC4), rgb(0xFF9E6B), rgb(0xFFD38A)] : [rgb(0x3FA9F0), rgb(0xBFEBFF)], from: P(wx, wy + r), to: P(wx, wy - r))
        c.saveGState(); c.addPath(glass); c.clip()
        if night {
            for i in 0..<26 { let a = CGFloat(i) * 2.4, q = r * sqrt(CGFloat(i) / 26); c.oval(wx + cos(a) * q, wy + sin(a) * q, i % 4 == 0 ? 2 : 1.1, i % 4 == 0 ? 2 : 1.1, rgb(0xFFFFFF, 0.9)) }
            c.oval(wx, wy + 4, r * 0.62, r * 0.62, rgb(0xFFF6C8, 0.16))   // the moon is a rubber duck
            c.saveGState(); c.translateBy(x: wx, y: wy - r * 0.38); let s = r / 125; c.scaleBy(x: s, y: s); drawDuck(c, mood: .sleep, gold: true); c.restoreGState()
        } else {
            c.oval(wx + r * 0.45, wy + r * 0.45, r * 0.2, r * 0.2, rgb(0xFFF1A0)); c.oval(wx + r * 0.45, wy + r * 0.45, r * 0.3, r * 0.3, rgb(0xFFF1A0, 0.35))
            c.saveGState(); c.translateBy(x: wx - r * 0.12, y: wy - r * 0.42); let s = r / 115; c.scaleBy(x: s, y: s)   // the cloud is suspiciously duck shaped
            for p in [bodyPath(), ell(20, 82, 25, 24), ell(47, 78, 15, 7), ell(-24, 24, 22, 14), ell(16, 22, 24, 14), ell(-46, 40, 14, 14)] { c.fill(p, rgb(0xFFFFFF, 0.93)) }
            c.restoreGState()
        }
        c.restoreGState()
        c.fill(rr(wx - 2.5, wy - r, 5, 2 * r, 0), rgb(0xFFF4EC)); c.fill(rr(wx - r, wy - 2.5, 2 * r, 5, 0), rgb(0xFFF4EC))
        // shower over the tub
        let tx = tubX(w), ty = ft - 70, px = tx - 120
        c.stroke({ let p = CGMutablePath(); p.move(to: P(px, ty + 140)); p.addLine(to: P(px, ty + 355)); p.addQuadCurve(to: P(px + 80, ty + 372), control: P(px, ty + 400)); return p }(), rgb(0xB98A22), 11)
        c.stroke({ let p = CGMutablePath(); p.move(to: P(px, ty + 140)); p.addLine(to: P(px, ty + 355)); p.addQuadCurve(to: P(px + 80, ty + 372), control: P(px, ty + 400)); return p }(), rgb(0xEFC459), 6)
        c.fill(poly([P(px + 66, ty + 372), P(px + 94, ty + 372), P(px + 112, ty + 348), P(px + 48, ty + 348)]), rgb(0xE5B23A)); c.fill(rr(px + 45, ty + 343, 70, 8, 4), rgb(0xF6D67E))
        // towel by the window
        let bx = w * 0.725, by = h * 0.80
        c.stroke({ let p = CGMutablePath(); p.move(to: P(bx - 6, by)); p.addLine(to: P(bx + 96, by)); return p }(), rgb(0xE5B23A), 7)
        c.fill(rr(bx + 8, by - 118, 74, 121, 5), rgb(0xFFF4EC)); c.fill(rr(bx + 8, by - 102, 74, 9, 0), rgb(0x36A3A6)); c.fill(rr(bx + 8, by - 88, 74, 4, 0), rgb(0x36A3A6))
        text("HIS", comic(17), rgb(0x23808A), center: P(bx + 45, by - 34)); text("HERS", comic(17), rgb(0x23808A), center: P(bx + 45, by - 52)); text("DUCKS'", comic(17), rgb(0xE05A1F), center: P(bx + 45, by - 71))
        c.saveGState(); c.translateBy(x: w * 0.228, y: h * 0.765); c.rotate(by: -0.035); c.scaleBy(x: 1.05, y: 1.05); c.translateBy(x: -80, y: -80); bannedPortrait(c); c.restoreGState()
        // framed photo
        if let u = Bundle.main.url(forResource: "messi", withExtension: "jpg"), let s = CGImageSourceCreateWithURL(u as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(s, 0, nil) {
            let ph = h * 0.242, pw = ph * CGFloat(img.width) / CGFloat(img.height)
            c.saveGState(); c.translateBy(x: w * 0.4645, y: h * 0.755); c.rotate(by: 0.012)
            c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -6), blur: 13, color: rgb(0x5A1530, 0.55)); c.fill(rr(-pw / 2 - 10, -ph / 2 - 10, pw + 20, ph + 20, 4), rgb(0xB98A22)); c.restoreGState()
            c.grad(rr(-pw / 2 - 10, -ph / 2 - 10, pw + 20, ph + 20, 4), [rgb(0xF6D67E), rgb(0xB98A22)], from: P(-pw / 2, ph / 2), to: P(pw / 2, -ph / 2)); c.fill(rr(-pw / 2 - 2, -ph / 2 - 2, pw + 4, ph + 4, 1), rgb(0x6E4E0E))
            c.interpolationQuality = .high; c.draw(img, in: CGRect(x: -pw / 2, y: -ph / 2, width: pw, height: ph)); c.restoreGState()
        }
        // bath mat
        let mx = w * 0.47, my = ft * 0.40, mw = min(w * 0.15, 220), mh = ft * 0.17
        let mat = poly([P(mx - mw, my - mh), P(mx + mw, my - mh), P(mx + mw * 0.83, my + mh), P(mx - mw * 0.83, my + mh)])
        c.stroke(mat, rgb(0x0C3A44, 0.3), 16); c.stroke(mat, rgb(0xE36E86), 11); c.fill(mat, rgb(0xF08EA1))
        c.saveGState(); c.translateBy(x: mx, y: my); c.scaleBy(x: 1, y: 0.62); text("NO DUCKS", slab(mw * 0.31), rgb(0xFFF4EC), center: P(0, 0)); c.restoreGState()
        if withProps {
            for (x, y, w2, draws) in [(tx, ty, tubW, [tubBack, tubFront]), (toiletX(w), ft - 55, 150, [toiletBack, toiletFront])] as [(CGFloat, CGFloat, CGFloat, [(CGContext) -> Void])] {
                for d in draws { c.saveGState(); c.translateBy(x: x - w2 / 2, y: y - 5); d(c); c.restoreGState() } }
        }
        if night { c.fill(rr(0, 0, w, h, 0), rgb(0x0A0F3C, 0.36)); c.radial(rr(0, 0, w, h, 0), [rgb(0xCFDcFF, 0.22), rgb(0xCFDCFF, 0)], at: P(wx, wy), r: h * 0.5) }
        else if dusk { c.fill(rr(0, 0, w, h, 0), rgb(0xFF7A2E, 0.10)) }
        c.grad(rr(0, h - 60, w, 60, 0), [rgb(0x3A0F24, 0.35), rgb(0x3A0F24, 0)], from: P(0, h), to: P(0, h - 60))
    }
}
func tubX(_ w: CGFloat) -> CGFloat { max(205, w * 0.15) }
func toiletX(_ w: CGFloat) -> CGFloat { w * 0.76 }
