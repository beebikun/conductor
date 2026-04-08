import SwiftUI

// MARK: - HSL Color Definition

struct HSLColor {
    let hue: Double        // 0-360
    let saturation: Double // 0-1
    let lightness: Double  // 0-1
    let alpha: Double

    init(h: Double, s: Double, l: Double, a: Double = 1.0) {
        self.hue = h
        self.saturation = s
        self.lightness = l
        self.alpha = a
    }

    /// Shift lightness by a delta, clamped to 0-1
    func withLightness(_ newL: Double) -> HSLColor {
        HSLColor(h: hue, s: saturation, l: max(0, min(1, newL)), a: alpha)
    }

    /// Convert HSL to SwiftUI Color (via RGB to avoid HSL/HSB model mismatch)
    var color: Color {
        let (r, g, b) = hslToRGB()
        return Color(red: r, green: g, blue: b, opacity: alpha)
    }

    /// Convert HSL to NSColor for AppKit interop
    var nsColor: NSColor {
        let (r, g, b) = hslToRGB()
        return NSColor(red: r, green: g, blue: b, alpha: alpha)
    }

    // HSL to RGB conversion
    private func hslToRGB() -> (Double, Double, Double) {
        let h = hue / 360.0
        let s = saturation
        let l = lightness

        if s == 0 {
            return (l, l, l)
        }

        let q = l < 0.5 ? l * (1 + s) : l + s - l * s
        let p = 2 * l - q

        func hueToRGB(_ p: Double, _ q: Double, _ t: Double) -> Double {
            var t = t
            if t < 0 { t += 1 }
            if t > 1 { t -= 1 }
            if t < 1.0/6.0 { return p + (q - p) * 6 * t }
            if t < 1.0/2.0 { return q }
            if t < 2.0/3.0 { return p + (q - p) * (2.0/3.0 - t) * 6 }
            return p
        }

        return (
            hueToRGB(p, q, h + 1.0/3.0),
            hueToRGB(p, q, h),
            hueToRGB(p, q, h - 1.0/3.0)
        )
    }
}

// MARK: - Color Palette

/// All colors from UX_DESIGN.md, defined in HSL for luminance shifting
struct ColorPalette {

    // MARK: Background Tiers (darkest to lightest at default luminance)
    // These shift dramatically with luminance

    static let base      = HSLColor(h: 230, s: 0.10, l: 0.07)   // Near-black
    static let surface   = HSLColor(h: 230, s: 0.08, l: 0.10)   // Very dark
    static let elevated  = HSLColor(h: 230, s: 0.08, l: 0.13)   // Dark modal bg
    static let overlay   = HSLColor(h: 230, s: 0.07, l: 0.17)   // Slightly lifted

    // MARK: Foreground Tiers (dimmest to brightest)

    static let muted     = HSLColor(h: 220, s: 0.08, l: 0.55)   // Subdued but readable
    static let secondary = HSLColor(h: 220, s: 0.10, l: 0.75)   // Clear secondary text
    static let primary   = HSLColor(h: 0,   s: 0.00, l: 1.00)   // White
    static let bright    = HSLColor(h: 0,   s: 0.00, l: 1.00)   // White

    // MARK: Signal Colors (shift minimally with luminance)

    static let sky       = HSLColor(h: 207, s: 0.72, l: 0.72)   // Punchier blue
    static let sage      = HSLColor(h: 145, s: 0.44, l: 0.68)   // Richer green
    static let sand      = HSLColor(h: 30,  s: 0.58, l: 0.73)   // Warmer sand
    static let rose      = HSLColor(h: 0,   s: 0.50, l: 0.66)   // Stronger red
    static let lavender  = HSLColor(h: 265, s: 0.44, l: 0.72)   // Richer purple
    static let amber     = HSLColor(h: 37,  s: 0.68, l: 0.65)   // Richer amber
}
