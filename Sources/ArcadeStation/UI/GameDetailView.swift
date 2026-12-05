import AppKit

protocol GameDetailViewDelegate: AnyObject {
    func detailViewDidRequestPlay(_ game: Game)
    func detailViewDidToggleFavorite(_ game: Game)
}

/// Scheda laterale del gioco selezionato: copertina, dati, descrizione, GIOCA.
final class GameDetailView: NSView {
    weak var delegate: GameDetailViewDelegate?
    private(set) var game: Game?

    private let placeholder = Theme.label("SELEZIONA UN GIOCO", font: Theme.display(14), color: Theme.textSecondary)
    private let content = NSStackView()
    private let cover = CoverView()
    private let titleLabel = Theme.label("", font: Theme.display(20))
    private let metaLabel = Theme.label("", font: Theme.body(13), color: Theme.neonCyan)
    private let statusLabel = Theme.label("", font: Theme.display(11))
    private let summaryLabel = Theme.label("", font: Theme.body(13), color: Theme.textPrimary)
    private lazy var playButton = NeonButton(title: "▶ GIOCA", color: Theme.neonGreen, fontSize: 20,
                                             target: self, action: #selector(play))
    private lazy var favoriteButton = NeonButton(title: "☆ PREFERITO", color: Theme.neonYellow, fontSize: 12,
                                                 target: self, action: #selector(toggleFavorite))

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.backgroundColor = Theme.panel.cgColor
        layer?.borderColor = Theme.panelBorder.cgColor
        layer?.borderWidth = 1

        summaryLabel.lineBreakMode = .byWordWrapping
        summaryLabel.maximumNumberOfLines = 0
        summaryLabel.preferredMaxLayoutWidth = 290
        titleLabel.lineBreakMode = .byWordWrapping
        titleLabel.maximumNumberOfLines = 2
        titleLabel.preferredMaxLayoutWidth = 290

        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 10
        content.translatesAutoresizingMaskIntoConstraints = false
        for v in [cover, titleLabel, metaLabel, statusLabel, summaryLabel, playButton, favoriteButton] as [NSView] {
            content.addArrangedSubview(v)
        }
        content.setCustomSpacing(18, after: summaryLabel)

        addSubview(placeholder)
        addSubview(content)
        NSLayoutConstraint.activate([
            placeholder.centerXAnchor.constraint(equalTo: centerXAnchor),
            placeholder.centerYAnchor.constraint(equalTo: centerYAnchor),
            content.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            cover.widthAnchor.constraint(equalTo: content.widthAnchor),
            cover.heightAnchor.constraint(equalTo: cover.widthAnchor, multiplier: 1.25),
            playButton.widthAnchor.constraint(equalTo: content.widthAnchor),
            playButton.heightAnchor.constraint(equalToConstant: 52),
            favoriteButton.widthAnchor.constraint(equalTo: content.widthAnchor),
        ])
        show(nil, favorite: false)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non supportato") }

    func show(_ game: Game?, favorite: Bool) {
        self.game = game
        placeholder.isHidden = game != nil
        content.isHidden = game == nil
        guard let game = game else { return }
        cover.game = game
        titleLabel.stringValue = game.title.uppercased()
        metaLabel.stringValue = [game.year, game.manufacturer, game.genre.displayName].compactMap { $0 }.joined(separator: " · ")
        statusLabel.stringValue = "\(game.emulator.displayName) — \(game.status.displayName.uppercased())"
        statusLabel.textColor = game.status.isPlayable ? Theme.neonGreen : Theme.warning
        summaryLabel.stringValue = game.summary
        favoriteButton.setNeonTitle(favorite ? "★ NEI PREFERITI" : "☆ AGGIUNGI AI PREFERITI")
        favoriteButton.isActive = favorite
        playButton.isEnabled = game.status.isPlayable
    }

    @objc private func play() { if let g = game { delegate?.detailViewDidRequestPlay(g) } }
    @objc private func toggleFavorite() { if let g = game { delegate?.detailViewDidToggleFavorite(g) } }
}
