import AppKit

protocol GameDetailViewDelegate: AnyObject {
    func detailViewDidRequestPlay(_ game: Game)
    func detailViewDidToggleFavorite(_ game: Game)
    func detailViewDidRequestControls(_ game: Game)
    func detailViewDidRequestSaves(_ game: Game)
    func detailViewDidChooseEmulator(_ game: Game, _ kind: EmulatorKind?)
    func detailViewDidRequestRemove(_ game: Game)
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
    private lazy var controlsButton = NeonButton(title: "🎮 TASTI", color: Theme.neonCyan, fontSize: 11,
                                                 target: self, action: #selector(controls))
    private let emulatorPopup = NSPopUpButton()
    private let emulatorLabel = Theme.label("Emulatore:", font: Theme.body(12, weight: .semibold), color: Theme.textSecondary)
    private lazy var emulatorRow: NSStackView = {
        emulatorPopup.translatesAutoresizingMaskIntoConstraints = false
        emulatorPopup.controlSize = .small
        emulatorPopup.font = Theme.body(12)
        emulatorPopup.target = self
        emulatorPopup.action = #selector(emulatorChosen)
        let row = NSStackView(views: [emulatorLabel, emulatorPopup])
        row.spacing = 8
        return row
    }()
    private lazy var savesButton = NeonButton(title: "💾 SALVATI", color: Theme.neonGreen, fontSize: 11,
                                              target: self, action: #selector(saves))
    private lazy var favoriteButton = NeonButton(title: "☆ PREFERITO", color: Theme.neonYellow, fontSize: 11,
                                                 target: self, action: #selector(toggleFavorite))

    private lazy var removeButton = NeonButton(title: "🗑 RIMUOVI DALLA COLLEZIONE", color: Theme.neonPink, fontSize: 10,
                                               target: self, action: #selector(remove))

    private lazy var secondaryRow: NSStackView = {
        let row = NSStackView(views: [favoriteButton, controlsButton, savesButton])
        row.orientation = .horizontal
        row.distribution = .fillEqually
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        return row
    }()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.backgroundColor = Theme.panel.cgColor
        layer?.borderColor = Theme.panelBorder.cgColor
        layer?.borderWidth = 1

        summaryLabel.lineBreakMode = .byWordWrapping
        summaryLabel.maximumNumberOfLines = 13
        summaryLabel.cell?.truncatesLastVisibleLine = true
        summaryLabel.preferredMaxLayoutWidth = 290
        titleLabel.lineBreakMode = .byWordWrapping
        titleLabel.maximumNumberOfLines = 2
        titleLabel.preferredMaxLayoutWidth = 290

        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 10
        content.translatesAutoresizingMaskIntoConstraints = false
        for v in [cover, titleLabel, metaLabel, statusLabel, emulatorRow, summaryLabel, playButton, secondaryRow, removeButton] as [NSView] {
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
            secondaryRow.widthAnchor.constraint(equalTo: content.widthAnchor),
            favoriteButton.heightAnchor.constraint(equalToConstant: 30),
            controlsButton.heightAnchor.constraint(equalToConstant: 30),
            savesButton.heightAnchor.constraint(equalToConstant: 30),
            removeButton.widthAnchor.constraint(equalTo: content.widthAnchor),
            removeButton.heightAnchor.constraint(equalToConstant: 24),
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
        var meta = [game.year, game.manufacturer, game.genre.displayName].compactMap { $0 }
        if game.system != .arcade { meta.insert(game.system.displayName, at: 0) }
        metaLabel.stringValue = meta.joined(separator: " · ")
        statusLabel.stringValue = "\(game.emulator.displayName) — \(game.status.displayName.uppercased())"
        statusLabel.textColor = game.status == .ok ? Theme.neonGreen : (game.status.isPlayable ? Theme.neonYellow : Theme.warning)
        var text = game.summary
        if let v = game.variant { text = "Versione: \(v)\n\n" + text }
        switch game.status {
        case .missingBios:
            text += "\n\n⚠ Serve il BIOS \(game.requiredBios ?? "")" + ".zip nella stessa cartella del gioco."
        case .incomplete:
            let files = game.missingFiles ?? []
            text += "\n\n⚠ Mancano \(files.count) file nell'archivio \(game.setName ?? "")" + ".zip"
                + (files.isEmpty ? "." : ": \(files.prefix(5).joined(separator: ", "))\(files.count > 5 ? "…" : "").")
                + (game.parentSet != nil ? " È un clone: serve anche \(game.parentSet!).zip." : "")
        case .unknown:
            text += "\n\nArchivio .7z: il contenuto non può essere verificato in anticipo, l'emulatore proverà comunque ad avviarlo."
        default: break
        }
        summaryLabel.stringValue = text
        favoriteButton.setNeonTitle(favorite ? "★ PREFERITO" : "☆ PREFERITI")
        favoriteButton.isActive = favorite
        playButton.isEnabled = game.status.isPlayable
        configureEmulatorPopup(for: game)
        savesButton.isEnabled = !game.isPreview
    }

    @objc private func play() { if let g = game { delegate?.detailViewDidRequestPlay(g) } }
    private func configureEmulatorPopup(for game: Game) {
        let options = (game.emulatorOptions ?? [:]).compactMap { (k, v) in EmulatorKind(rawValue: k).map { ($0, v) } }
            .sorted { $0.0.rawValue < $1.0.rawValue }
        emulatorRow.isHidden = options.count < 2 || game.isPreview
        summaryLabel.maximumNumberOfLines = emulatorRow.isHidden ? 13 : 10
        guard !emulatorRow.isHidden else { return }
        emulatorPopup.removeAllItems()
        let auto = game.autoEmulator ?? game.emulator
        emulatorPopup.addItem(withTitle: "Automatico (\(auto.displayName))")
        emulatorPopup.lastItem?.representedObject = nil
        for (kind, missing) in options {
            let note = missing == 0 ? "" : " – \(missing) file diversi"
            emulatorPopup.addItem(withTitle: kind.displayName + note)
            emulatorPopup.lastItem?.representedObject = kind.rawValue
        }
        if game.emulator != auto, let i = emulatorPopup.itemArray.firstIndex(where: { ($0.representedObject as? String) == game.emulator.rawValue }) {
            emulatorPopup.selectItem(at: i)
        } else {
            emulatorPopup.selectItem(at: 0)
        }
    }

    @objc private func emulatorChosen() {
        guard let g = game else { return }
        let raw = emulatorPopup.selectedItem?.representedObject as? String
        delegate?.detailViewDidChooseEmulator(g, raw.flatMap(EmulatorKind.init(rawValue:)))
    }

    @objc private func remove() { if let g = game { delegate?.detailViewDidRequestRemove(g) } }
    @objc private func saves() { if let g = game { delegate?.detailViewDidRequestSaves(g) } }
    @objc private func controls() { if let g = game { delegate?.detailViewDidRequestControls(g) } }
    @objc private func toggleFavorite() { if let g = game { delegate?.detailViewDidToggleFavorite(g) } }
}
