import AppKit

/// Schermata principale: intestazione, barra laterale (sezioni + generi), griglia, scheda gioco.
final class LibraryViewController: NSViewController {
    enum Section: CaseIterable {
        case all, favorites, recent, attention
        var title: String {
            switch self {
            case .all: return "TUTTI I GIOCHI"
            case .favorites: return "★ PREFERITI"
            case .recent: return "⟲ RECENTI"
            case .attention: return "⚠ DA SISTEMARE"
            }
        }
    }

    private let library: LibraryStore
    private let controllers: ControllerMonitor
    private let launcher: GameLauncher
    private var launcherObserver: NSObjectProtocol?
    private let playingOverlay = NSView()
    private let playingLabel = Theme.label("", font: Theme.display(26), color: Theme.neonGreen)
    private let playingHint = Theme.label("", font: Theme.body(15), color: Theme.textSecondary)

    private var section: Section = .all
    private var genre: Genre?
    private var platform: PlatformGroup?
    private var searchText = ""
    private var visibleGames: [Game] = []

    private let searchField = NSSearchField()
    private let collectionView = GameCollectionView()
    private let scrollView = NSScrollView()
    private let detailView = GameDetailView()
    private let countLabel = Theme.label("", font: Theme.display(12), color: Theme.textSecondary)
    private let emptyStack = NSStackView()
    private let emptyTitle = Theme.label("", font: Theme.display(18), color: Theme.neonPink)
    private let emptyText = Theme.label("", font: Theme.body(13), color: Theme.textSecondary)
    private var sectionButtons: [Section: NeonButton] = [:]
    private var genreButtons: [NeonButton] = []    // indice 0 = tutti i generi
    private var platformButtons: [NeonButton] = []  // tag -1 = tutti
    private var discButton = NeonButton(title: "", color: Theme.neonYellow, fontSize: 12, target: nil, action: nil)
    private let scanLabel = Theme.label("", font: Theme.display(11), color: Theme.neonYellow)
    private var romManagerWindow: NSWindow?
    private var observer: NSObjectProtocol?

    init(library: LibraryStore, controllers: ControllerMonitor, launcher: GameLauncher) {
        self.library = library
        self.controllers = controllers
        self.launcher = launcher
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non supportato") }

    private var progressObserver: NSObjectProtocol?

    deinit {
        if let o = observer { NotificationCenter.default.removeObserver(o) }
        if let o = progressObserver { NotificationCenter.default.removeObserver(o) }
        if let o = launcherObserver { NotificationCenter.default.removeObserver(o) }
    }

    // MARK: Costruzione interfaccia

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 1400, height: 860))
        root.wantsLayer = true
        root.layer?.backgroundColor = Theme.background.cgColor
        view = root

        let header = buildHeader()
        let sidebar = buildSidebar()
        let gridArea = buildGrid()
        detailView.delegate = self

        for v in [header, sidebar, gridArea, detailView] { root.addSubview(v) }
        buildPlayingOverlay(in: root)
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: root.topAnchor, constant: 28),
            header.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            header.trailingAnchor.constraint(equalTo: detailView.leadingAnchor, constant: -24),
            header.heightAnchor.constraint(equalToConstant: 56),

            sidebar.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 16),
            sidebar.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            sidebar.widthAnchor.constraint(equalToConstant: 200),

            gridArea.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 16),
            gridArea.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor, constant: 20),
            gridArea.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            gridArea.trailingAnchor.constraint(equalTo: detailView.leadingAnchor, constant: -16),

            detailView.topAnchor.constraint(equalTo: root.topAnchor),
            detailView.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            detailView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            detailView.widthAnchor.constraint(equalToConstant: 340),
        ])
    }

    /// Velo mostrato sopra la libreria mentre un gioco è in esecuzione.
    private func buildPlayingOverlay(in root: NSView) {
        playingOverlay.translatesAutoresizingMaskIntoConstraints = false
        playingOverlay.wantsLayer = true
        playingOverlay.layer?.backgroundColor = Theme.background.withAlphaComponent(0.92).cgColor
        playingOverlay.isHidden = true
        playingLabel.wantsLayer = true
        Theme.applyGlow(to: playingLabel.layer, color: Theme.neonGreen, radius: 12)
        playingLabel.alignment = .center
        playingHint.alignment = .center
        playingHint.maximumNumberOfLines = 0
        let stop = NeonButton(title: "■ CHIUDI IL GIOCO", color: Theme.neonPink, fontSize: 14, target: self, action: #selector(stopGame))
        func small(_ t: String, _ c: NSColor, _ a: Selector) -> NeonButton {
            let b = NeonButton(title: t, color: c, fontSize: 12, target: self, action: a)
            b.heightAnchor.constraint(equalToConstant: 32).isActive = true
            b.widthAnchor.constraint(equalToConstant: 150).isActive = true
            return b
        }
        discButton = small("💿 CAMBIA DISCO", Theme.neonYellow, #selector(nextDisc))
        let controls = NSStackView(views: [
            small("⏸ PAUSA", Theme.neonYellow, #selector(pauseGame)),
            small("💾 SALVA STATO", Theme.neonGreen, #selector(saveState)),
            small("↺ CARICA STATO", Theme.neonCyan, #selector(loadState)),
            small("📷 SCREENSHOT", Theme.neonCyan, #selector(takeScreenshot)),
            discButton,
        ])
        controls.spacing = 10
        stop.heightAnchor.constraint(equalToConstant: 40).isActive = true
        stop.widthAnchor.constraint(equalToConstant: 260).isActive = true
        let stack = NSStackView(views: [playingLabel, playingHint, controls, stop])
        stack.orientation = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        playingOverlay.addSubview(stack)
        root.addSubview(playingOverlay)
        NSLayoutConstraint.activate([
            playingOverlay.topAnchor.constraint(equalTo: root.topAnchor),
            playingOverlay.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            playingOverlay.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            playingOverlay.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            stack.centerXAnchor.constraint(equalTo: playingOverlay.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: playingOverlay.centerYAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: 700),
        ])
    }

    private func updatePlayingOverlay() {
        if let g = launcher.running {
            playingLabel.stringValue = "▶ IN GIOCO: \(g.title.uppercased())"
            discButton.isHidden = !(g.system == .ps1 && (g.romPath ?? "").lowercased().hasSuffix(".m3u"))
            playingHint.stringValue = "Premi Esc per uscire dal gioco e tornare qui.\n"
                + "Tastiera: frecce = movimento · X / Z = pulsanti · Invio = Start · Maiusc destro = Gettone\n"
                + "P = pausa · F2 / F4 = salva / carica stato · F8 = screenshot · F1 = menu\n"
                + "Controller: OPTIONS + SHARE (1 s) = esci · R3 / L3 = salva / carica stato · SHARE + R2 = cambia filtro video · touchpad = pausa"
            playingOverlay.isHidden = false
        } else {
            playingOverlay.isHidden = true
        }
    }

    @objc private func stopGame() { launcher.stop() }
    @objc private func pauseGame() { RetroArchCommand.send("PAUSE_TOGGLE") }
    @objc private func saveState() { ControllerBridge.saveRequests += 1; RetroArchCommand.send("SAVE_STATE") }
    @objc private func loadState() { RetroArchCommand.send("LOAD_STATE") }
    @objc private func takeScreenshot() { RetroArchCommand.send("SCREENSHOT") }
    /// Giochi su più dischi: apre il vassoio, passa al disco successivo e lo richiude.
    @objc private func nextDisc() {
        AppLog.write("Cambio disco richiesto")
        RetroArchCommand.send("DISK_EJECT_TOGGLE")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { RetroArchCommand.send("DISK_NEXT") }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { RetroArchCommand.send("DISK_EJECT_TOGGLE") }
    }

    private func buildHeader() -> NSView {
        let header = NSView()
        header.translatesAutoresizingMaskIntoConstraints = false
        let logo = NeonLogoView()
        let status = ControllerStatusView(monitor: controllers)
        let romButton = NeonButton(title: "⚙ ROM", color: Theme.neonYellow, fontSize: 12, target: self, action: #selector(openRomManager))
        romButton.toolTip = "Gestione ROM: cartelle, scansione, BIOS"

        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchField.placeholderString = "Cerca un gioco…"
        searchField.font = Theme.body(15)
        searchField.target = self
        searchField.action = #selector(searchChanged)
        searchField.sendsSearchStringImmediately = true

        for v in [logo, searchField, romButton, status] { header.addSubview(v) }
        NSLayoutConstraint.activate([
            logo.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            logo.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            searchField.leadingAnchor.constraint(equalTo: logo.trailingAnchor, constant: 32),
            searchField.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            searchField.widthAnchor.constraint(greaterThanOrEqualToConstant: 180),
            searchField.widthAnchor.constraint(lessThanOrEqualToConstant: 380),
            romButton.leadingAnchor.constraint(greaterThanOrEqualTo: searchField.trailingAnchor, constant: 16),
            romButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            romButton.heightAnchor.constraint(equalToConstant: 34),
            status.leadingAnchor.constraint(equalTo: romButton.trailingAnchor, constant: 12),
            status.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            status.centerYAnchor.constraint(equalTo: header.centerYAnchor),
        ])
        return header
    }

    private func buildSidebar() -> NSView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        for s in Section.allCases {
            let b = NeonButton(title: s.title, color: Theme.neonCyan, fontSize: 12, target: self, action: #selector(sectionTapped(_:)))
            sectionButtons[s] = b
            stack.addArrangedSubview(b)
            b.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }

        let genresTitle = Theme.label("GENERI", font: Theme.display(11), color: Theme.textSecondary)
        stack.addArrangedSubview(genresTitle)
        stack.setCustomSpacing(22, after: sectionButtons[.attention]!)

        let allGenres = NeonButton(title: "TUTTI", color: Theme.neonPink, fontSize: 11, target: self, action: #selector(genreTapped(_:)))
        allGenres.tag = -1
        genreButtons.append(allGenres)
        for (i, g) in Genre.allCases.enumerated() {
            let b = NeonButton(title: g.displayName.uppercased(), color: Theme.color(for: g), fontSize: 11,
                               target: self, action: #selector(genreTapped(_:)))
            b.tag = i
            genreButtons.append(b)
        }
        for b in genreButtons {
            stack.addArrangedSubview(b)
            b.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        return stack
    }

    private func buildGrid() -> NSView {
        let area = NSView()
        area.translatesAutoresizingMaskIntoConstraints = false

        let layout = AdaptiveGridLayout()
        layout.minimumInteritemSpacing = 18
        layout.minimumLineSpacing = 22
        layout.sectionInset = NSEdgeInsets(top: 12, left: 8, bottom: 30, right: 8)

        collectionView.collectionViewLayout = layout
        collectionView.register(GameCardItem.self, forItemWithIdentifier: GameCardItem.identifier)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.isSelectable = true
        collectionView.allowsMultipleSelection = false
        collectionView.backgroundColors = [.clear]
        collectionView.onActivate = { [weak self] in self?.playSelected() }
        collectionView.onDelete = { [weak self] in self?.removeSelectedGame() }
        collectionView.onContextMenu = { [weak self] ip in
            guard let self = self else { return nil }
            self.collectionView.selectionIndexPaths = [ip]
            self.collectionView(self.collectionView, didSelectItemsAt: [ip])
            let m = NSMenu()
            m.addItem(withTitle: "▶ Gioca", action: #selector(self.playSelectedAction), keyEquivalent: "").target = self
            m.addItem(withTitle: "🗑 Rimuovi dalla collezione…", action: #selector(self.removeSelectedGame), keyEquivalent: "").target = self
            return m
        }

        scrollView.documentView = collectionView
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.scrollerStyle = .overlay
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        emptyStack.orientation = .vertical
        emptyStack.spacing = 14
        emptyStack.translatesAutoresizingMaskIntoConstraints = false
        emptyText.alignment = .center
        emptyText.maximumNumberOfLines = 0
        emptyText.preferredMaxLayoutWidth = 420
        let chooseButton = NeonButton(title: "SCEGLI CARTELLA ROM…", color: Theme.neonPink, fontSize: 14,
                                      target: self, action: #selector(chooseRomFolderAction))
        chooseButton.identifier = NSUserInterfaceItemIdentifier("chooseButton")
        let freeButton = NeonButton(title: "★ SCARICA GIOCHI GRATUITI", color: Theme.neonGreen, fontSize: 14,
                                    target: self, action: #selector(downloadFreeGames))
        freeButton.identifier = NSUserInterfaceItemIdentifier("freeButton")
        emptyStack.alignment = .centerX
        for v in [emptyTitle, emptyText, chooseButton, freeButton] { emptyStack.addArrangedSubview(v) }

        countLabel.alignment = .right
        let platforms = NSStackView()
        platforms.spacing = 8
        platforms.translatesAutoresizingMaskIntoConstraints = false
        let allP = NeonButton(title: "TUTTI", color: Theme.neonCyan, fontSize: 11, target: self, action: #selector(platformTapped(_:)))
        allP.tag = -1
        platformButtons.append(allP)
        for (i, p) in PlatformGroup.allCases.enumerated() {
            let color: NSColor
            switch p {
            case .c64: color = Theme.neonYellow
            case .playstation: color = Theme.neonCyan
            case .nintendo: color = Theme.neonPink
            case .sega: color = Theme.neonGreen
            case .arcade: color = Theme.neonCyan
            }
            let b = NeonButton(title: p.displayName.uppercased(), color: color,
                               fontSize: 11, target: self, action: #selector(platformTapped(_:)))
            b.tag = i
            platformButtons.append(b)
        }
        platformButtons.forEach { platforms.addArrangedSubview($0) }

        for v in [platforms, scanLabel, countLabel, scrollView, emptyStack] as [NSView] { area.addSubview(v) }
        NSLayoutConstraint.activate([
            platforms.topAnchor.constraint(equalTo: area.topAnchor),
            platforms.leadingAnchor.constraint(equalTo: area.leadingAnchor, constant: 8),
            scanLabel.centerYAnchor.constraint(equalTo: platforms.centerYAnchor),
            scanLabel.leadingAnchor.constraint(greaterThanOrEqualTo: platforms.trailingAnchor, constant: 12),
            scanLabel.trailingAnchor.constraint(equalTo: countLabel.leadingAnchor, constant: -12),
            countLabel.centerYAnchor.constraint(equalTo: platforms.centerYAnchor),
            countLabel.trailingAnchor.constraint(equalTo: area.trailingAnchor, constant: -8),
            scrollView.topAnchor.constraint(equalTo: platforms.bottomAnchor, constant: 8),
            scrollView.leadingAnchor.constraint(equalTo: area.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: area.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: area.bottomAnchor),
            emptyStack.centerXAnchor.constraint(equalTo: area.centerXAnchor),
            emptyStack.centerYAnchor.constraint(equalTo: area.centerYAnchor),
        ])
        return area
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        observer = NotificationCenter.default.addObserver(forName: LibraryStore.didChange, object: library, queue: .main) {
            [weak self] _ in self?.reload(keepSelection: true)
        }
        progressObserver = NotificationCenter.default.addObserver(forName: LibraryStore.scanProgress, object: library, queue: .main) {
            [weak self] note in
            guard let self = self else { return }
            let f = (note.userInfo?["fraction"] as? Double) ?? 0
            self.scanLabel.stringValue = self.library.isScanning ? "SCANSIONE ROM… \(Int(f * 100))%" : ""
            if !self.library.isScanning { self.updateChrome() }
        }
        launcherObserver = NotificationCenter.default.addObserver(forName: GameLauncher.stateChanged, object: launcher, queue: .main) {
            [weak self] _ in self?.updatePlayingOverlay()
        }
        reload(keepSelection: false)
        // Aggiorna la libreria all'avvio (legge solo gli indici degli archivi: è veloce).
        if !library.user.romFolders.isEmpty { library.rescan() }
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeFirstResponder(collectionView)
    }

    // MARK: Filtri e dati

    private func reload(keepSelection: Bool) {
        let previous = detailView.game?.id
        var list: [Game]
        switch section {
        case .all: list = library.games
        case .favorites: list = library.favoriteGames
        case .recent: list = library.recentGames
        case .attention: list = library.gamesNeedingAttention
        }
        if let g = genre { list = list.filter { $0.genre == g } }
        if let p = platform { list = list.filter { $0.system.group == p } }
        let query = searchText.trimmingCharacters(in: .whitespaces)
        if !query.isEmpty {
            list = list.filter {
                $0.title.localizedCaseInsensitiveContains(query) || $0.id.localizedCaseInsensitiveContains(query)
                    || ($0.manufacturer ?? "").localizedCaseInsensitiveContains(query)
                    || ($0.setName ?? "").localizedCaseInsensitiveContains(query)
            }
        }
        visibleGames = list
        collectionView.reloadData()

        // Ripristina la selezione se il gioco è ancora visibile.
        if keepSelection, let id = previous, let idx = visibleGames.firstIndex(where: { $0.id == id }) {
            let ip = IndexPath(item: idx, section: 0)
            collectionView.selectionIndexPaths = [ip]
            detailView.show(visibleGames[idx], favorite: library.isFavorite(visibleGames[idx]))
        } else {
            detailView.show(nil, favorite: false)
        }
        updateChrome()
    }

    private func updateChrome() {
        for (s, b) in sectionButtons { b.isActive = (s == section) }
        for b in genreButtons {
            b.isActive = (b.tag == -1 && genre == nil) || (genre != nil && b.tag == Genre.allCases.firstIndex(of: genre!))
        }
        for b in platformButtons {
            b.isActive = (b.tag == -1 && platform == nil) || (platform != nil && b.tag == PlatformGroup.allCases.firstIndex(of: platform!))
        }
        countLabel.stringValue = "\(visibleGames.count) GIOCHI"

        let isEmpty = visibleGames.isEmpty
        emptyStack.isHidden = !isEmpty
        scrollView.isHidden = isEmpty
        let chooseButton = emptyStack.arrangedSubviews.first { $0.identifier?.rawValue == "chooseButton" }
        let freeButton = emptyStack.arrangedSubviews.first { $0.identifier?.rawValue == "freeButton" }
        freeButton?.isHidden = !library.games.isEmpty || library.isScanning
        if library.games.isEmpty {
            emptyTitle.stringValue = library.isScanning ? "SCANSIONE IN CORSO…" : "LA SALA È VUOTA"
            if library.isScanning {
                emptyText.stringValue = "Sto cercando i giochi nelle tue cartelle."
            } else if library.user.romFolders.isEmpty {
                emptyText.stringValue = "Scegli la cartella che contiene i tuoi giochi (arcade o Commodore 64): ARCADE STATION li riconoscerà e creerà la libreria."
            } else {
                emptyText.stringValue = "Nessun gioco riconosciuto in: \(library.user.romFolders.joined(separator: ", ")).\nApri ⚙ ROM per vedere i dettagli della scansione."
            }
            chooseButton?.isHidden = library.isScanning
        } else {
            emptyTitle.stringValue = "NESSUN RISULTATO"
            emptyText.stringValue = section == .attention ? "Nessun gioco da sistemare: tutto pronto!" :
                section == .recent ? "Non hai ancora giocato a nessun gioco." :
                section == .favorites ? "Aggiungi giochi ai preferiti con il pulsante ☆ nella scheda." :
                "Nessun gioco corrisponde ai filtri attuali."
            chooseButton?.isHidden = true
        }
    }

    @objc private func searchChanged() {
        searchText = searchField.stringValue
        reload(keepSelection: true)
    }

    @objc private func sectionTapped(_ sender: NeonButton) {
        guard let s = sectionButtons.first(where: { $0.value === sender })?.key else { return }
        section = s
        reload(keepSelection: true)
    }

    @objc private func platformTapped(_ sender: NeonButton) {
        platform = sender.tag >= 0 ? PlatformGroup.allCases[sender.tag] : nil
        reload(keepSelection: true)
    }

    @objc func downloadFreeGames() {
        guard let window = view.window else { return }
        FreeGames.runInteractive(library: library, window: window) { [weak self] text in
            self?.scanLabel.stringValue = text
        }
    }

    @objc func openRomManager() {
        guard let window = view.window, window.attachedSheet == nil else { return }
        let vc = RomManagerViewController(library: library)
        let sheet = NSWindow(contentViewController: vc)
        sheet.styleMask = [.titled, .resizable]
        sheet.setContentSize(NSSize(width: 860, height: 640))
        romManagerWindow = sheet
        window.beginSheet(sheet) { [weak self] _ in self?.romManagerWindow = nil }
    }

    @objc private func genreTapped(_ sender: NeonButton) {
        genre = sender.tag >= 0 ? Genre.allCases[sender.tag] : nil
        reload(keepSelection: true)
    }

    func focusSearch() { view.window?.makeFirstResponder(searchField) }

    // MARK: Cartella ROM

    @objc private func chooseRomFolderAction() { chooseRomFolder() }

    func chooseRomFolder() {
        guard let window = view.window else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Usa questa cartella"
        panel.message = "Scegli la cartella che contiene i giochi (.zip, .7z, .d64, .t64, .prg, .crt…)"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url, let self = self else { return }
            self.library.addRomFolder(url.path)
            self.library.rescan()
        }
    }

    // MARK: Avvio

    @objc func playSelectedAction() { playSelected() }

    private func playSelected() {
        guard let game = detailView.game else { return }
        detailViewDidRequestPlay(game)
    }
}

// MARK: - Griglia

extension LibraryViewController: NSCollectionViewDataSource, NSCollectionViewDelegate {
    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        visibleGames.count
    }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let item = collectionView.makeItem(withIdentifier: GameCardItem.identifier, for: indexPath)
        if let card = item as? GameCardItem {
            let game = visibleGames[indexPath.item]
            card.configure(with: game, favorite: library.isFavorite(game))
        }
        return item
    }

    func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
        guard let ip = indexPaths.first, ip.item < visibleGames.count else { return }
        let game = visibleGames[ip.item]
        detailView.show(game, favorite: library.isFavorite(game))
    }

    func collectionView(_ collectionView: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) {
        if collectionView.selectionIndexPaths.isEmpty { detailView.show(nil, favorite: false) }
    }
}

// MARK: - Scheda gioco

extension LibraryViewController: GameDetailViewDelegate {
    func detailViewDidRequestPlay(_ game: Game) { play(game, entrySlot: nil) }

    /// Rimozione dalla collezione: nascondere (i file restano) oppure spostare i file nel Cestino.
    func detailViewDidRequestRemove(_ game: Game) {
        guard let window = view.window, !launcher.isRunning else { return }
        let files = LibraryStore.files(of: game).filter { FileManager.default.fileExists(atPath: $0.path) }
        let alert = NSAlert()
        alert.messageText = "Rimuovere \(game.title) dalla collezione?"
        var info = "• NASCONDI: il gioco sparisce dalla libreria, il file resta dov'è. "
            + "Puoi farlo ricomparire dal menu Libreria → Mostra di nuovo i giochi nascosti.\n\n"
            + "• SPOSTA NEL CESTINO: anche il file del gioco va nel Cestino del Mac (si può recuperare finché non svuoti il Cestino)."
        if !files.isEmpty {
            info += "\n\nFile: " + files.prefix(6).map { $0.lastPathComponent }.joined(separator: ", ") + (files.count > 6 ? "…" : "")
        }
        if game.system == .arcade {
            info += "\n\nAttenzione: alcuni giochi arcade (versioni alternative) usano i file di questo gioco; nel dubbio scegli NASCONDI."
        }
        alert.informativeText = info
        alert.addButton(withTitle: "Nascondi")
        alert.addButton(withTitle: "Sposta nel Cestino")
        alert.addButton(withTitle: "Annulla")
        if files.isEmpty { alert.buttons[1].isEnabled = false }
        alert.beginSheetModal(for: window) { [weak self] r in
            guard let self = self else { return }
            switch r {
            case .alertFirstButtonReturn:
                self.library.hide(game)
            case .alertSecondButtonReturn:
                let result = self.library.moveToTrash(game)
                if !result.failed.isEmpty {
                    let a = NSAlert()
                    a.messageText = "Alcuni file non sono stati spostati nel Cestino"
                    a.informativeText = result.failed.joined(separator: "\n") + "\n\nIl gioco è stato comunque nascosto dalla collezione."
                    a.beginSheetModal(for: window, completionHandler: nil)
                }
            default: break
            }
        }
    }

    /// Rimuove il gioco selezionato (tasto Cancella, menu Libreria o clic destro).
    @objc func removeSelectedGame() {
        if let g = selectedGame { detailViewDidRequestRemove(g) }
    }

    func detailViewDidRequestSaves(_ game: Game) {
        (NSApp.delegate as? AppDelegate)?.openSaveBrowser(for: game) { [weak self] g, slot in
            self?.play(g, entrySlot: slot)
        }
    }

    /// Avvia un gioco; con `entrySlot` riparte dallo stato salvato in quello slot.
    func play(_ game: Game, entrySlot: Int?) {
        guard let window = view.window, !launcher.isRunning else { return }
        guard game.status.isPlayable else {
            let alert = NSAlert()
            alert.messageText = "\(game.title) non può essere avviato"
            alert.informativeText = "Stato: \(game.status.displayName). Apri ⚙ ROM per vedere quali file mancano."
            alert.beginSheetModal(for: window, completionHandler: nil)
            return
        }
        if game.isPreview {
            let alert = NSAlert()
            alert.messageText = "Gioco di anteprima"
            alert.informativeText = "Questa è una voce fittizia per provare l'interfaccia: non c'è un gioco da avviare."
            alert.beginSheetModal(for: window, completionHandler: nil)
            return
        }
        library.recordPlayed(game)
        let extra = entrySlot.map { ["--entryslot", "\($0)"] } ?? []
        if let slot = entrySlot { AppLog.write("Riprendi \(game.title) dallo slot \(slot)") }
        launcher.launch(game, extraArguments: extra) { [weak self] outcome in
            guard let self = self else { return }
            // Ritorno alla libreria in primo piano.
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            self.library.addPlayTime(outcome.duration, to: outcome.game)
            if let error = outcome.error {
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = "\(outcome.game.title) non è partito correttamente"
                alert.informativeText = error + "\n\nRegistro completo: menu Aiuto → Mostra registro emulatore."
                alert.beginSheetModal(for: window, completionHandler: nil)
            } else if let notice = outcome.notice {
                let alert = NSAlert()
                alert.messageText = "Salvataggio di stato"
                alert.informativeText = notice
                alert.beginSheetModal(for: window, completionHandler: nil)
            }
        }
    }

    func detailViewDidChooseEmulator(_ game: Game, _ kind: EmulatorKind?) {
        library.setEmulator(kind, for: game)
        if let updated = library.game(withID: game.id) {
            detailView.show(updated, favorite: library.isFavorite(updated))
            if let k = kind, (updated.emulatorOptions?[k.rawValue] ?? 0) > 0, let window = view.window {
                let a = NSAlert()
                a.messageText = "\(k.displayName) per \(updated.title)"
                a.informativeText = "I file del tuo archivio non corrispondono tutti a quelli attesi da \(k.displayName) "
                    + "(\(updated.emulatorOptions?[k.rawValue] ?? 0) diversi). Il gioco potrebbe partire lo stesso: provalo. "
                    + "Se non parte, torna su \"Automatico\"."
                a.beginSheetModal(for: window, completionHandler: nil)
            }
        }
    }

    func detailViewDidToggleFavorite(_ game: Game) {
        library.toggleFavorite(game)
    }

    /// Gioco selezionato nella griglia (per aprire i tasti del controller dal menu).
    var selectedGame: Game? {
        guard let ip = collectionView.selectionIndexPaths.first, ip.item < visibleGames.count else { return nil }
        return visibleGames[ip.item]
    }

    func detailViewDidRequestControls(_ game: Game) {
        (NSApp.delegate as? AppDelegate)?.openControllerConfig(for: game)
    }
}

/// Collection view che avvia il gioco con Invio o doppio clic.
final class GameCollectionView: NSCollectionView {
    var onActivate: (() -> Void)?
    var onDelete: (() -> Void)?
    var onContextMenu: ((IndexPath) -> NSMenu?)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 || event.keyCode == 76 { onActivate?() }
        else if event.keyCode == 51 || event.keyCode == 117 { onDelete?() }   // Cancella / Canc
        else { super.keyDown(with: event) }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let p = convert(event.locationInWindow, from: nil)
        guard let ip = indexPathForItem(at: p) else { return nil }
        return onContextMenu?(ip)
    }

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        if event.clickCount == 2 { onActivate?() }
    }
}
