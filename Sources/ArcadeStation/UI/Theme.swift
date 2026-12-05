import AppKit

/// Palette e stili "sala giochi anni '80/'90".
enum Theme {
    static let background   = NSColor(calibratedRed: 0.035, green: 0.027, blue: 0.075, alpha: 1)
    static let panel        = NSColor(calibratedRed: 0.075, green: 0.055, blue: 0.14, alpha: 1)
    static let panelBorder  = NSColor(calibratedRed: 0.25, green: 0.18, blue: 0.45, alpha: 1)
    static let neonPink     = NSColor(calibratedRed: 1.0, green: 0.18, blue: 0.62, alpha: 1)
    static let neonCyan     = NSColor(calibratedRed: 0.10, green: 0.92, blue: 1.0, alpha: 1)
    static let neonYellow   = NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.20, alpha: 1)
    static let neonGreen    = NSColor(calibratedRed: 0.30, green: 1.0, blue: 0.45, alpha: 1)
    static let textPrimary  = NSColor(calibratedWhite: 0.96, alpha: 1)
    static let textSecondary = NSColor(calibratedRed: 0.70, green: 0.66, blue: 0.85, alpha: 1)
    static let warning      = NSColor(calibratedRed: 1.0, green: 0.55, blue: 0.20, alpha: 1)

    static func display(_ size: CGFloat) -> NSFont {
        // Font arcade monospazio di sistema, disponibile su 10.15.
        NSFont.monospacedSystemFont(ofSize: size, weight: .heavy)
    }

    static func body(_ size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        NSFont.systemFont(ofSize: size, weight: weight)
    }

    static func color(for genre: Genre) -> NSColor {
        switch genre {
        case .fighting: return neonPink
        case .beatEmUp: return NSColor(calibratedRed: 1.0, green: 0.35, blue: 0.25, alpha: 1)
        case .platform: return neonGreen
        case .racing:   return neonYellow
        case .shooter:  return neonCyan
        case .sports:   return NSColor(calibratedRed: 0.45, green: 0.55, blue: 1.0, alpha: 1)
        case .puzzle:   return NSColor(calibratedRed: 0.75, green: 0.40, blue: 1.0, alpha: 1)
        case .classic:  return NSColor(calibratedRed: 1.0, green: 0.65, blue: 0.10, alpha: 1)
        }
    }

    /// Applica un alone neon al layer di una vista.
    static func applyGlow(to layer: CALayer?, color: NSColor, radius: CGFloat = 10, opacity: Float = 0.9) {
        guard let layer = layer else { return }
        layer.shadowColor = color.cgColor
        layer.shadowRadius = radius
        layer.shadowOpacity = opacity
        layer.shadowOffset = .zero
    }

    static func label(_ text: String, font: NSFont, color: NSColor = Theme.textPrimary) -> NSTextField {
        let l = NSTextField(labelWithString: text)
        l.font = font
        l.textColor = color
        l.translatesAutoresizingMaskIntoConstraints = false
        l.lineBreakMode = .byTruncatingTail
        return l
    }
}
