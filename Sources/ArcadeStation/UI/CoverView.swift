import AppKit

/// Copertina del gioco. Se esiste un'immagine la mostra, altrimenti genera
/// una "locandina" in stile synthwave con il titolo (funziona offline).
final class CoverView: NSView {
    var game: Game? { didSet { loadImage(); needsDisplay = true } }
    private var image: NSImage?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.masksToBounds = true
        translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non supportato") }

    override var isFlipped: Bool { true }

    private func loadImage() {
        image = nil
        if let path = game?.coverPath, FileManager.default.fileExists(atPath: path) {
            image = NSImage(contentsOfFile: path)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let game = game else {
            Theme.panel.setFill(); bounds.fill(); return
        }
        if let image = image {
            Theme.background.setFill(); bounds.fill()
            let fit = aspectFit(image.size, in: bounds)
            image.draw(in: fit, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            return
        }
        drawGenerated(game)
    }

    private func aspectFit(_ size: NSSize, in rect: NSRect) -> NSRect {
        guard size.width > 0, size.height > 0 else { return rect }
        let scale = min(rect.width / size.width, rect.height / size.height)
        let w = size.width * scale, h = size.height * scale
        return NSRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h)
    }

    private func drawGenerated(_ game: Game) {
        let accent = Theme.color(for: game.genre)
        let b = bounds

        // Cielo sfumato
        let sky = NSGradient(colors: [Theme.background, accent.blended(withFraction: 0.65, of: Theme.background) ?? accent,
                                      accent.withAlphaComponent(0.85)])
        sky?.draw(in: b, angle: 90)

        // Sole a strisce
        let sunSize = b.width * 0.55
        let sunRect = NSRect(x: b.midX - sunSize / 2, y: b.height * 0.30, width: sunSize, height: sunSize)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(ovalIn: sunRect).addClip()
        NSGradient(starting: Theme.neonYellow, ending: Theme.neonPink)?.draw(in: sunRect, angle: 90)
        Theme.background.withAlphaComponent(0.9).setFill()
        var y = sunRect.midY
        var h: CGFloat = 2
        while y < sunRect.maxY {
            NSRect(x: sunRect.minX, y: y, width: sunRect.width, height: h).fill()
            y += h + 6; h += 1.2
        }
        NSGraphicsContext.restoreGraphicsState()

        // Pavimento a griglia prospettica
        let horizon = b.height * 0.62
        Theme.background.setFill()
        NSRect(x: 0, y: horizon, width: b.width, height: b.height - horizon).fill()
        accent.withAlphaComponent(0.7).setStroke()
        let grid = NSBezierPath(); grid.lineWidth = 1
        var gy = horizon; var step: CGFloat = 4
        while gy < b.height { grid.move(to: NSPoint(x: 0, y: gy)); grid.line(to: NSPoint(x: b.width, y: gy)); gy += step; step *= 1.35 }
        for i in -8...8 {
            grid.move(to: NSPoint(x: b.midX + CGFloat(i) * 6, y: horizon))
            grid.line(to: NSPoint(x: b.midX + CGFloat(i) * b.width / 3, y: b.height))
        }
        grid.stroke()

        // Titolo
        let para = NSMutableParagraphStyle(); para.alignment = .center
        let shadow = NSShadow(); shadow.shadowColor = accent; shadow.shadowBlurRadius = 8
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: Theme.display(max(14, b.width * 0.1)), .foregroundColor: Theme.textPrimary,
            .paragraphStyle: para, .shadow: shadow,
        ]
        let titleRect = NSRect(x: 10, y: 14, width: b.width - 20, height: b.height * 0.32)
        (game.title.uppercased() as NSString).draw(with: titleRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                                                   attributes: titleAttrs)

        if let year = game.year {
            let yAttrs: [NSAttributedString.Key: Any] = [.font: Theme.display(12), .foregroundColor: Theme.neonCyan, .paragraphStyle: para]
            (year as NSString).draw(in: NSRect(x: 0, y: b.height - 26, width: b.width, height: 18), withAttributes: yAttrs)
        }
    }
}
