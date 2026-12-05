import AppKit

/// Schermata principale: intestazione, barra laterale (sezioni + generi), griglia, scheda gioco.
final class LibraryViewController: NSViewController {
    enum Section: CaseIterable {
        case all, favorites, recent
        var title: String {
            switch self {
            case .all: return "TUTTI I GIOCHI"
            case .favorites: return "★ PREFERITI"
            case .recent: return "⟲ RECENTI"
            }
        }
    }

    private let library: LibraryStore
    private let controllers: ControllerMonitor

    private var section: Section = .all
    private var genre: Genre?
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
    private var observer: NSObjectProtocol?

    init(library: LibraryStore, controllers: ControllerMonitor) {
        self.library = library
        self.controllers = controllers
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non supportato") }

    deinit { if let o = observer { NotificationCenter.default.removeObserver(o) } }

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

    private func buildHeader() -> NSView {
        let header = NSView()
        header.translatesAutoresizingMaskIntoConstraints = false
        let logo = NeonLogoView()
        let status = ControllerStatusView(monitor: controllers)

        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchField.placeholderString = "Cerca un gioco…"
        searchField.font = Theme.body(15)
        searchField.target = self
        searchField.action = #selector(searchChanged)
        searchField.sendsSearchStringImmediately = true

        for v in [logo, searchField, status] { header.addSubview(v) }
        NSLayoutConstraint.activate([
            logo.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            logo.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            searchField.leadingAnchor.constraint(equalTo: logo.trailingAnchor, constant: 32),
            searchField.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            searchField.widthAnchor.constraint(greaterThanOrEqualToConstant: 180),
            searchField.widthAnchor.constraint(lessThanOrEqualToConstant: 380),
            status.leadingAnchor.constraint(greaterThanOrEqualTo: searchField.trailingAnchor, constant: 16),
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
        stack.setCustomSpacing(22, after: sectionButtons[.recent]!)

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

        let layout = NSCollectionViewFlowLayout()
        layout.itemSize = NSSize(width: GameCardItem.minWidth, height: GameCardItem.height(forWidth: GameCardItem.minWidth))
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
        for v in [emptyTitle, emptyText, chooseButton] { emptyStack.addArrangedSubview(v) }

        countLabel.alignment = .right
        for v in [countLabel, scrollView, emptyStack] as [NSView] { area.addSubview(v) }
        NSLayoutConstraint.activate([
            countLabel.topAnchor.constraint(equalTo: area.topAnchor),
            countLabel.trailingAnchor.constraint(equalTo: area.trailingAnchor, constant: -8),
            scrollView.topAnchor.constraint(equalTo: countLabel.bottomAnchor, constant: 4),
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
        reload(keepSelection: false)
    }

    /// Allarga le card per riempire la riga senza buchi tra le colonne.
    override func viewDidLayout() {
        super.viewDidLayout()
        guard let layout = collectionView.collectionViewLayout as? NSCollectionViewFlowLayout else { return }
        let available = scrollView.contentSize.width - layout.sectionInset.left - layout.sectionInset.right - 1
        guard available > 0 else { return }
        let spacing = layout.minimumInteritemSpacing
        var columns = max(1, Int((available + spacing) / (GameCardItem.minWidth + spacing)))
        var width = (available - spacing * CGFloat(columns - 1)) / CGFloat(columns)
        let widerWidth = (available - spacing * CGFloat(columns)) / CGFloat(columns + 1)
        if width > GameCardItem.maxWidth && widerWidth >= GameCardItem.minWidth { columns += 1; width = widerWidth }
        width = floor(max(GameCardItem.minWidth, width))
        let size = NSSize(width: width, height: GameCardItem.height(forWidth: width))
        if layout.itemSize != size { layout.itemSize = size }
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
        }
        if let g = genre { list = list.filter { $0.genre == g } }
        let query = searchText.trimmingCharacters(in: .whitespaces)
        if !query.isEmpty {
            list = list.filter {
                $0.title.localizedCaseInsensitiveContains(query) || $0.id.localizedCaseInsensitiveContains(query)
                    || ($0.manufacturer ?? "").localizedCaseInsensitiveContains(query)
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
        countLabel.stringValue = "\(visibleGames.count) GIOCHI"

        let isEmpty = visibleGames.isEmpty
        emptyStack.isHidden = !isEmpty
        scrollView.isHidden = isEmpty
        let chooseButton = emptyStack.arrangedSubviews.first { $0.identifier?.rawValue == "chooseButton" }
        if library.games.isEmpty {
            emptyTitle.stringValue = "LA SALA È VUOTA"
            emptyText.stringValue = library.user.romFolders.isEmpty
                ? "Scegli la cartella che contiene le tue ROM: ARCADE STATION la analizzerà e creerà la libreria."
                : "Cartella ROM impostata: \(library.user.romFolders.joined(separator: ", "))\nLa scansione automatica arriva nella Fase 4."
            chooseButton?.isHidden = false
        } else {
            emptyTitle.stringValue = "NESSUN RISULTATO"
            emptyText.stringValue = section == .recent ? "Non hai ancora giocato a nessun gioco." :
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
        panel.message = "Scegli la cartella che contiene le ROM (file .zip / .7z)"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url, let self = self else { return }
            self.library.setRomFolders([url.path])
        }
    }

    // MARK: Avvio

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
    func detailViewDidRequestPlay(_ game: Game) {
        guard let window = view.window else { return }
        guard game.status.isPlayable else {
            let alert = NSAlert()
            alert.messageText = "\(game.title) non può essere avviato"
            alert.informativeText = "Stato: \(game.status.displayName). Controlla che i file ROM e BIOS siano completi."
            alert.beginSheetModal(for: window, completionHandler: nil)
            return
        }
        library.recordPlayed(game)
        let alert = NSAlert()
        alert.messageText = "▶ \(game.title)"
        alert.informativeText = "Il motore di emulazione (MAME) verrà collegato nella Fase 5. "
            + "Il gioco è stato comunque registrato nei Recenti per verificare la cronologia."
        alert.beginSheetModal(for: window, completionHandler: nil)
    }

    func detailViewDidToggleFavorite(_ game: Game) {
        library.toggleFavorite(game)
    }
}

/// Collection view che avvia il gioco con Invio o doppio clic.
final class GameCollectionView: NSCollectionView {
    var onActivate: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 || event.keyCode == 76 { onActivate?() } else { super.keyDown(with: event) }
    }

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        if event.clickCount == 2 { onActivate?() }
    }
}
