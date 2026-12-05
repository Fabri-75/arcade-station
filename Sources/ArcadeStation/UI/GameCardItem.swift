import AppKit

/// Card della griglia: copertina + titolo + anno/genere, con alone al passaggio e alla selezione.
final class GameCardItem: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("GameCardItem")
    static let minWidth: CGFloat = 180
    static let maxWidth: CGFloat = 230
    /// Altezza della card per una certa larghezza (copertina 4:5 + titolo + dati).
    static func height(forWidth w: CGFloat) -> CGFloat { (w - 16) * 1.25 + 66 }

    private let cover = CoverView()
    private let titleLabel = Theme.label("", font: Theme.body(14, weight: .bold))
    private let metaLabel = Theme.label("", font: Theme.body(11), color: Theme.textSecondary)
    private let favoriteBadge = Theme.label("★", font: Theme.body(18, weight: .bold), color: Theme.neonYellow)
    private let statusBadge = Theme.label("", font: Theme.display(9), color: Theme.background)
    private var hovering = false

    override func loadView() {
        let root = HoverView()
        root.wantsLayer = true
        root.layer?.cornerRadius = 12
        root.layer?.borderWidth = 2
        root.onHover = { [weak self] inside in self?.hovering = inside; self?.updateHighlight() }
        view = root

        statusBadge.wantsLayer = true
        statusBadge.layer?.cornerRadius = 0
        favoriteBadge.setContentCompressionResistancePriority(.required, for: .horizontal)
        favoriteBadge.setContentHuggingPriority(.required, for: .horizontal)
        statusBadge.drawsBackground = false
        statusBadge.alignment = .center

        for v in [cover, titleLabel, metaLabel, favoriteBadge, statusBadge] { root.addSubview(v) }
        NSLayoutConstraint.activate([
            cover.topAnchor.constraint(equalTo: root.topAnchor, constant: 8),
            cover.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 8),
            cover.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -8),
            cover.heightAnchor.constraint(equalTo: cover.widthAnchor, multiplier: 1.25),
            titleLabel.topAnchor.constraint(equalTo: cover.bottomAnchor, constant: 8),
            titleLabel.leadingAnchor.constraint(equalTo: cover.leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: favoriteBadge.leadingAnchor, constant: -4),
            metaLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            metaLabel.leadingAnchor.constraint(equalTo: cover.leadingAnchor),
            metaLabel.trailingAnchor.constraint(equalTo: cover.trailingAnchor),
            favoriteBadge.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            favoriteBadge.trailingAnchor.constraint(equalTo: cover.trailingAnchor),
            // Striscia di stato sul fondo della copertina (l'anno resta nella riga dati).
            statusBadge.leadingAnchor.constraint(equalTo: cover.leadingAnchor),
            statusBadge.trailingAnchor.constraint(equalTo: cover.trailingAnchor),
            statusBadge.bottomAnchor.constraint(equalTo: cover.bottomAnchor),
            statusBadge.heightAnchor.constraint(equalToConstant: 22),
        ])
        updateHighlight()
    }

    func configure(with game: Game, favorite: Bool) {
        cover.game = game
        titleLabel.stringValue = game.title
        metaLabel.stringValue = [game.year, game.genre.displayName].compactMap { $0 }.joined(separator: " · ")
        favoriteBadge.stringValue = favorite ? "★" : ""
        statusBadge.isHidden = game.status.isPlayable
        statusBadge.stringValue = "⚠ \(game.status.displayName.uppercased())"
        statusBadge.layer?.backgroundColor = Theme.warning.cgColor
        view.toolTip = game.title
    }

    override var isSelected: Bool { didSet { updateHighlight() } }

    private func updateHighlight() {
        guard isViewLoaded else { return }
        let accent = isSelected ? Theme.neonCyan : Theme.neonPink
        let lit = isSelected || hovering
        view.layer?.backgroundColor = (lit ? Theme.panel : Theme.panel.withAlphaComponent(0.5)).cgColor
        view.layer?.borderColor = (lit ? accent : Theme.panelBorder.withAlphaComponent(0.5)).cgColor
        Theme.applyGlow(to: view.layer, color: accent, radius: lit ? 14 : 0, opacity: lit ? 0.9 : 0)
    }
}

/// Vista che segnala entrata/uscita del mouse.
final class HoverView: NSView {
    var onHover: ((Bool) -> Void)?
    private var tracking: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    override func mouseEntered(with event: NSEvent) { onHover?(true) }
    override func mouseExited(with event: NSEvent) { onHover?(false) }
}
