import AppKit

/// Logo "ARCADE STATION" con alone neon e leggero sfarfallio da insegna.
final class NeonLogoView: NSView {
    private let arcade = Theme.label("ARCADE", font: Theme.display(30), color: Theme.neonPink)
    private let station = Theme.label("STATION", font: Theme.display(30), color: Theme.neonCyan)

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false
        for l in [arcade, station] {
            l.wantsLayer = true
            addSubview(l)
        }
        Theme.applyGlow(to: arcade.layer, color: Theme.neonPink, radius: 12)
        Theme.applyGlow(to: station.layer, color: Theme.neonCyan, radius: 12)
        NSLayoutConstraint.activate([
            arcade.leadingAnchor.constraint(equalTo: leadingAnchor),
            arcade.centerYAnchor.constraint(equalTo: centerYAnchor),
            station.leadingAnchor.constraint(equalTo: arcade.trailingAnchor, constant: 12),
            station.centerYAnchor.constraint(equalTo: centerYAnchor),
            station.trailingAnchor.constraint(equalTo: trailingAnchor),
            heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non supportato") }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, station.layer?.animation(forKey: "flicker") == nil else { return }
        // Sfarfallio discreto di "STATION", come un'insegna vera.
        let flicker = CAKeyframeAnimation(keyPath: "opacity")
        flicker.values = [1, 1, 0.55, 1, 0.75, 1, 1]
        flicker.keyTimes = [0, 0.86, 0.88, 0.90, 0.92, 0.94, 1]
        flicker.duration = 6
        flicker.repeatCount = .infinity
        station.layer?.add(flicker, forKey: "flicker")
    }
}
