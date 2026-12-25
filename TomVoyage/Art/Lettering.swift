import CoreGraphics
import CoreText
import Foundation

/// Poster lettering, cut from the Futura that comes with every Apple device.
enum Lettering {
    static let heavy = "Futura-CondensedExtraBold", bold = "Futura-Bold", plain = "Futura-Medium"

    /// The outline of a line of text, starting at 0, 0.
    static func path(_ text: String, _ size: Double, font: String = heavy, tracking: Double = 0) -> CGPath {
        let f = CTFontCreateWithName(font as CFString, size, nil), out = CGMutablePath()
        var x = 0.0
        for c in text.utf16 {
            var unit = c, glyph = CGGlyph(0), advance = CGSize.zero
            CTFontGetGlyphsForCharacters(f, &unit, &glyph, 1)
            CTFontGetAdvancesForGlyphs(f, .horizontal, &glyph, &advance, 1)
            if let p = CTFontCreatePathForGlyph(f, glyph, nil) { out.addPath(p, transform: CGAffineTransform(translationX: x, y: 0)) }
            x += advance.width + tracking
        }
        return out
    }

    /// Large letters with a lit face and a long shadow, on a sheet that just fits them.
    static func image(_ text: String, _ size: Double, face: Tone, shadow: Ink, rim: Ink? = nil, font: String = heavy, tracking: Double = 0,
                      deep: Double = 0.07, scale: Double) -> CGImage {
        let p = path(text, size, font: font, tracking: tracking), b = p.boundingBoxOfPath, d = size * deep, pad = size * 0.06 + d + 2
        let c = Canvas(b.width + pad * 2, b.height + pad * 2, scale: scale, origin: CGPoint(x: pad - b.minX, y: pad - b.minY))
        if let rim { c.line(p, rim, size * 0.11) }
        for k in stride(from: d, through: 0.5, by: -0.75) { c.fill(p.moved(-k * 0.8, -k), shadow) }
        c.form(p, face, size * 0.028, size * 0.03)
        return c.image
    }
}
