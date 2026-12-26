// Squeaks, honks and one disco track, all synthesised at launch.
import AVFoundation

final class Sound {
    static var muted = UserDefaults.standard.bool(forKey: "muted") { didSet { UserDefaults.standard.set(muted, forKey: "muted"); if muted { live.forEach { $0.stop() }; live = [] } } }
    static var silentForTest = false
    private static var live: [AVAudioPlayer] = []
    private static let sr = 32000.0

    static func play(_ d: Data, volume: Float = 0.35, rate: Float = 1) {
        guard !muted, !silentForTest, let p = try? AVAudioPlayer(data: d) else { return }
        live.removeAll { !$0.isPlaying }
        guard live.count < 8 else { return }
        p.enableRate = true; p.rate = rate; p.volume = volume; p.play(); live.append(p)
    }
    private static func make(_ secs: Double, _ f: (Double) -> Double) -> Data {
        let n = Int(secs * sr); var d = Data()
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        d.append("RIFF".data(using: .ascii)!); u32(UInt32(36 + n * 2)); d.append("WAVEfmt ".data(using: .ascii)!)
        u32(16); u16(1); u16(1); u32(UInt32(sr)); u32(UInt32(sr) * 2); u16(2); u16(16); d.append("data".data(using: .ascii)!); u32(UInt32(n * 2))
        for i in 0..<n { let t = Double(i) / sr, fade = min(1, (secs - t) * 200); u16(UInt16(bitPattern: Int16(max(-1, min(1, f(t) * fade)) * 30000))) }
        return d
    }
    private static func chirp(_ secs: Double, _ f0: Double, _ f1: Double, _ f2: Double, harmonics: Int = 4, buzz: Double = 0) -> Data {
        var ph = 0.0
        return make(secs) { t in
            let u = t / secs, f = u < 0.5 ? f0 + (f1 - f0) * u * 2 : f1 + (f2 - f1) * (u - 0.5) * 2
            ph += 2 * .pi * f * (1 + buzz * sin(t * 2 * .pi * 38)) / sr
            var v = 0.0; for h in 1...harmonics { v += sin(ph * Double(h)) / Double(h) }
            return v * 0.5 * sin(.pi * pow(u, 0.6))
        }
    }
    static let squeak = chirp(0.24, 950, 1750, 1050, harmonics: 3)
    static let quack = chirp(0.2, 420, 520, 330, harmonics: 9, buzz: 0.12)
    static let quaaack = chirp(0.75, 400, 500, 300, harmonics: 9, buzz: 0.14)
    /// Fweet-fweeew: one rising note, a breath, then up and all the way down.
    static let whistle: Data = { var ph = 0.0; return make(1.15) { (t: Double) -> Double in
        var f = 0.0, v = 0.0
        if t < 0.38 { let u = t / 0.38; f = 1050 + 1250 * u * u; v = sin(.pi * pow(u, 0.7)) }
        else if t > 0.5 { let u = (t - 0.5) / 0.65; f = u < 0.35 ? 1050 + 950 * sin(.pi / 2 * u / 0.35) : 2000 - 1150 * pow((u - 0.35) / 0.65, 0.8); v = sin(.pi * pow(u, 0.6)) }
        ph += 2 * .pi * f / sr
        let breath: Double = Double.random(in: -1...1) * 0.03
        return (sin(ph) * 0.6 + breath) * v } }()
    static let honk = chirp(0.42, 300, 345, 270, harmonics: 12, buzz: 0.07)
    static let pop = chirp(0.09, 900, 500, 220, harmonics: 1)
    static let boing = chirp(0.35, 180, 620, 260, harmonics: 2, buzz: 0.1)
    static let splash: Data = { var l = 0.0; return make(0.5) { (t: Double) -> Double in l += (Double.random(in: -1...1) - l) * 0.25; return l * 1.6 * exp(-t * 8) } }()
    static let raspberry: Data = make(0.55) { (t: Double) -> Double in
        let w: Double = 2 * .pi * (62 - 40 * t) * t
        let gate: Double = sin(w) > 0 ? 1.0 : 0.15
        let noise: Double = Double.random(in: -1...1)
        return noise * 0.45 * gate * (1 - t / 0.55)
    }
    static let siren: Data = { var ph = 0.0; return make(2.4) { (t: Double) -> Double in
        ph += 2 * .pi * (760 + 260 * sin(2 * .pi * t * 1.25)) / sr
        return (sin(ph) + 0.35 * sin(ph * 2)) * 0.5 * min(1, t * 12) } }()
    static let clang = chirp(0.3, 640, 610, 590, harmonics: 11, buzz: 0.02)
    static let flood: Data = { var l = 0.0; return make(2.0) { (t: Double) -> Double in l += (Double.random(in: -1...1) - l) * (0.06 + 0.1 * t); return l * 3 * sin(.pi * t / 2) } }()
    static let disco: Data = {
        let bass = [55.0, 55, 65.41, 55, 73.42, 73.42, 82.41, 65.41]
        return make(8) { (t: Double) -> Double in
            let b: Double = t * 2, beat: Double = b - floor(b), h: Double = b * 2 - floor(b * 2)
            let n: Double = bass[Int(b / 2) % 8] * (Int(b * 2) % 2 == 0 ? 2 : 4)
            let kf: Double = 50 + 60 * exp(-beat * 18)
            let kick: Double = sin(.pi * kf * beat) * exp(-beat * 7) * 0.8
            let hat: Double = Double.random(in: -1...1) * exp(-abs(h - 0.5) * 40) * 0.16
            let w: Double = 2 * .pi * t
            var bs: Double = sin(w * n); bs += 0.4 * sin(w * n * 2); bs *= exp(-h * 3) * 0.35
            var chord: Double = sin(w * 440); chord += sin(w * 523.25); chord += sin(w * 659.25)
            chord *= beat > 0.5 ? exp(-(beat - 0.5) * 12) * 0.12 : 0
            return kick + hat + bs + chord
        }
    }()
}
