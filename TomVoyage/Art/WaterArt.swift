import CoreGraphics
import Foundation

/// Water and lava: a still body, and a crest that slides along it.
enum WaterArt {
    static let crest = 256.0

    static func body(_ height: Double, _ s: Scheme, lava: Bool, scale: Double) -> CGImage {
        let c = Canvas(crest, height, scale: scale), deep = min(height, 420)
        let ink = s.water.map { $0.faded(lava ? 1 : 0.72) }
        c.fill(c.bounds, ink[3])
        c.bands(ink, in: CGRect(x: 0, y: height - deep, width: crest, height: deep))
        guard lava else { return c.image }
        var dice = Dice(6)
        for _ in 0..<Int(height / 14) {
            let y = dice.roll(0, height - 14), w = 20 + dice.roll() * 60, x = dice.roll(0, crest)
            for turn in [-crest, 0, crest] { c.fill(ellipse(x + turn, y, w / 2, 2 + dice.roll() * 3), s.water[dice.pick(2)].faded(0.8)) }
        }
        return c.image
    }

    static func surface(_ s: Scheme, lava: Bool, scale: Double, back: Bool) -> CGImage {
        let c = Canvas(crest, 40, scale: scale), phase = back ? 1.9 : 0.0, tall = lava ? 5.0 : 4.0
        func y(_ x: Double) -> Double { 20 + sin(x / crest * 4 * .pi + phase) * tall + sin(x / crest * 10 * .pi + phase * 2) * 1.4 }
        let xs = Array(stride(from: -8.0, through: crest + 8, by: 8))
        let body = polygon(xs.map { ($0, y($0)) } + [(crest + 8, 0), (-8, 0)])
        if back { c.fill(body, lava ? s.water[2] : s.water[0].faded(0.55)); return c.image }
        c.fill(body, lava ? s.water[1] : s.water[0].faded(0.72))
        c.line(stroke(xs.map { ($0, y($0) - 1) }), lava ? s.water[0] : s.water[0].mixed(Ink(0xffffff), 0.62), 4)
        if !lava { for x in [30.0, 118, 190] { c.line(stroke([(x, 8), (x + 26, 8)]), s.water[0].mixed(Ink(0xffffff), 0.4), 2.6) } }
        return c.image
    }
}
