import AppKit

/// Finestra "Gestione ROM": cartelle, scansione, importazione, BIOS e file non riconosciuti.
final class RomManagerViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
    private let library: LibraryStore
    private let foldersTable = NSTableView()
    private let progress = NSProgressIndicator()
    private let progressLabel = Theme.label("", font: Theme.body(12), color: Theme.textSecondary)
    private let summaryLabel = Theme.label("", font: Theme.display(13))
    private let detailsText = NSTextView()
    private lazy var scanButton = NeonButton(title: "⟳ SCANSIONA ORA", color: Theme.neonGreen, fontSize: 13, target: self, action: #selector(scan))
    private lazy var addButton = NeonButton(title: "+ AGGIUNGI CARTELLA", color: Theme.neonCyan, fontSize: 12, target: self, action: #selector(addFolder))
    private lazy var removeButton = NeonButton(title: "− RIMUOVI", color: Theme.neonPink, fontSize: 12, target: self, action: #selector(removeFolder))
    private lazy var importButton = NeonButton(title: "⇩ IMPORTA ROM…", color: Theme.neonYellow, fontSize: 12, target: self, action: #selector(importRoms))
    private lazy var revealButton = NeonButton(title: "APRI NEL FINDER", color: Theme.textSecondary, fontSize: 12, target: self, action: #selector(reveal))
    private lazy var freeButton = NeonButton(title: "★ GIOCHI GRATUITI", color: Theme.neonGreen, fontSize: 12, target: self, action: #selector(freeGames))
    private lazy var closeButton = NeonButton(title: "CHIUDI", color: Theme.neonCyan, fontSize: 13, target: self, action: #selector(close))
    private var observers: [NSObjectProtocol] = []

    init(library: LibraryStore) {
        self.library = library
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non supportato") }

    deinit { observers.forEach { NotificationCenter.default.removeObserver($0) } }

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 860, height: 640))
        root.wantsLayer = true
        root.layer?.backgroundColor = Theme.panel.cgColor
        view = root

        let title = Theme.label("GESTIONE ROM", font: Theme.display(22), color: Theme.neonPink)
        title.wantsLayer = true
        Theme.applyGlow(to: title.layer, color: Theme.neonPink, radius: 8)
        let foldersTitle = Theme.label("CARTELLE ROM", font: Theme.display(11), color: Theme.textSecondary)

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("path"))
        column.resizingMask = .autoresizingMask
        foldersTable.addTableColumn(column)
        foldersTable.headerView = nil
        foldersTable.dataSource = self
        foldersTable.delegate = self
        foldersTable.backgroundColor = Theme.background
        foldersTable.rowHeight = 24
        foldersTable.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        let tableScroll = NSScrollView()
        tableScroll.documentView = foldersTable
        tableScroll.hasVerticalScroller = true
        tableScroll.translatesAutoresizingMaskIntoConstraints = false
        tableScroll.wantsLayer = true
        tableScroll.layer?.borderColor = Theme.panelBorder.cgColor
        tableScroll.layer?.borderWidth = 1

        progress.style = .bar
        progress.isIndeterminate = false
        progress.minValue = 0; progress.maxValue = 1
        progress.translatesAutoresizingMaskIntoConstraints = false

        detailsText.isEditable = false
        detailsText.drawsBackground = true
        detailsText.backgroundColor = Theme.background
        detailsText.textContainerInset = NSSize(width: 10, height: 10)
        let detailsScroll = NSScrollView()
        detailsScroll.documentView = detailsText
        detailsScroll.hasVerticalScroller = true
        detailsScroll.translatesAutoresizingMaskIntoConstraints = false
        detailsText.autoresizingMask = [.width]
        detailsText.isVerticallyResizable = true
        detailsText.textContainer?.widthTracksTextView = true

        let folderButtons = NSStackView(views: [addButton, removeButton, revealButton, importButton])
        folderButtons.spacing = 10
        folderButtons.translatesAutoresizingMaskIntoConstraints = false

        for v in [title, foldersTitle, tableScroll, folderButtons, scanButton, progress, progressLabel, summaryLabel, detailsScroll, freeButton, closeButton] as [NSView] {
            root.addSubview(v)
        }
        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: root.topAnchor, constant: 22),
            title.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            foldersTitle.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 18),
            foldersTitle.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            tableScroll.topAnchor.constraint(equalTo: foldersTitle.bottomAnchor, constant: 6),
            tableScroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            tableScroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),
            tableScroll.heightAnchor.constraint(equalToConstant: 96),
            folderButtons.topAnchor.constraint(equalTo: tableScroll.bottomAnchor, constant: 10),
            folderButtons.leadingAnchor.constraint(equalTo: tableScroll.leadingAnchor),
            scanButton.centerYAnchor.constraint(equalTo: folderButtons.centerYAnchor),
            scanButton.trailingAnchor.constraint(equalTo: tableScroll.trailingAnchor),
            progress.topAnchor.constraint(equalTo: folderButtons.bottomAnchor, constant: 16),
            progress.leadingAnchor.constraint(equalTo: tableScroll.leadingAnchor),
            progress.trailingAnchor.constraint(equalTo: tableScroll.trailingAnchor),
            progressLabel.topAnchor.constraint(equalTo: progress.bottomAnchor, constant: 4),
            progressLabel.leadingAnchor.constraint(equalTo: tableScroll.leadingAnchor),
            progressLabel.trailingAnchor.constraint(equalTo: tableScroll.trailingAnchor),
            summaryLabel.topAnchor.constraint(equalTo: progressLabel.bottomAnchor, constant: 12),
            summaryLabel.leadingAnchor.constraint(equalTo: tableScroll.leadingAnchor),
            summaryLabel.trailingAnchor.constraint(equalTo: tableScroll.trailingAnchor),
            detailsScroll.topAnchor.constraint(equalTo: summaryLabel.bottomAnchor, constant: 10),
            detailsScroll.leadingAnchor.constraint(equalTo: tableScroll.leadingAnchor),
            detailsScroll.trailingAnchor.constraint(equalTo: tableScroll.trailingAnchor),
            detailsScroll.bottomAnchor.constraint(equalTo: closeButton.topAnchor, constant: -16),
            closeButton.trailingAnchor.constraint(equalTo: tableScroll.trailingAnchor),
            freeButton.leadingAnchor.constraint(equalTo: tableScroll.leadingAnchor),
            freeButton.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),
            closeButton.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -20),
        ])
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: LibraryStore.didChange, object: library, queue: .main) { [weak self] _ in self?.refresh() })
        observers.append(nc.addObserver(forName: LibraryStore.scanProgress, object: library, queue: .main) { [weak self] note in
            guard let self = self else { return }
            let f = (note.userInfo?["fraction"] as? Double) ?? 0
            self.progress.doubleValue = f
            let item = (note.userInfo?["item"] as? String) ?? ""
            self.progressLabel.stringValue = self.library.isScanning ? "Scansione… \(Int(f * 100))%  \(item)" : self.progressLabel.stringValue
            self.updateButtons()
        })
        refresh()
    }

    // MARK: Dati

    private func refresh() {
        foldersTable.reloadData()
        updateButtons()
        guard let r = library.lastReport else {
            summaryLabel.stringValue = library.user.romFolders.isEmpty ? "AGGIUNGI UNA CARTELLA PER INIZIARE" : "NESSUNA SCANSIONE ANCORA"
            summaryLabel.textColor = Theme.textSecondary
            setDetails(RomManagerViewController.helpText)
            return
        }
        let df = DateFormatter(); df.dateStyle = .short; df.timeStyle = .short; df.locale = Locale(identifier: "it_IT")
        if !library.isScanning { progressLabel.stringValue = "Ultima scansione: \(df.string(from: r.date))" }
        summaryLabel.stringValue = "✔ \(r.playable) PRONTI   ⚠ \(r.incomplete) INCOMPLETI   ⚠ \(r.missingBios) SENZA BIOS   ? \(r.unverified) NON VERIFICABILI"
        summaryLabel.textColor = Theme.neonGreen
        setDetails(reportText(for: r))
    }

    private func reportText(for r: ScanReport) -> NSAttributedString {
        let out = NSMutableAttributedString()
        func heading(_ s: String) {
            out.append(NSAttributedString(string: s + "\n", attributes: [.font: Theme.display(12), .foregroundColor: Theme.neonCyan]))
        }
        func line(_ s: String, _ color: NSColor = Theme.textPrimary) {
            out.append(NSAttributedString(string: s + "\n", attributes: [.font: Theme.body(12), .foregroundColor: color]))
        }
        if let err = library.catalogError { line("⚠ " + err, Theme.warning); line("") }
        for e in r.errors { line("⚠ " + e, Theme.warning) }

        heading("BIOS RICHIESTI")
        if r.bios.isEmpty { line("Nessun BIOS richiesto dai giochi trovati.", Theme.textSecondary) }
        for b in r.bios {
            line("\(b.present ? "✔" : "✖") \(b.name).zip — \(b.title) (serve a \(b.neededBy) giochi)", b.present ? Theme.neonGreen : Theme.warning)
        }
        if library.games.contains(where: { $0.system == .ps1 }) {
            if let found = r.consoleBios, !found.isEmpty {
                line("✔ BIOS PlayStation: \(found.map { ($0 as NSString).lastPathComponent }.joined(separator: ", "))", Theme.neonGreen)
            } else {
                line("PlayStation: nessun BIOS trovato, si usa quello interno dell'emulatore (va bene per quasi tutti i giochi). "
                     + "Se possiedi un BIOS originale (es. scph5502.bin) mettilo in una cartella delle ROM.", Theme.textSecondary)
            }
        }
        line("")

        let attention = library.gamesNeedingAttention
        heading("GIOCHI DA SISTEMARE (\(attention.count))")
        if attention.isEmpty { line("Nessuno: tutti i giochi riconosciuti sono completi.", Theme.textSecondary) }
        for g in attention.prefix(150) {
            var s = "• \(g.title) [\(g.setName ?? g.system.displayName)] — \(g.status.displayName)"
            if let bios = g.requiredBios, g.status == .missingBios { s += ": serve \(bios).zip" }
            if let m = g.missingFiles, g.status == .incomplete { s += ": mancano \(m.count) file (\(m.prefix(3).joined(separator: ", "))\(m.count > 3 ? "…" : ""))" }
            line(s, Theme.warning)
        }
        line("")

        heading("FILE NON RICONOSCIUTI (\(r.unrecognized.count))")
        if r.unrecognized.isEmpty { line("Nessuno.", Theme.textSecondary) }
        else { line("Non corrispondono a nessun gioco arcade, Commodore 64 o console riconosciuto.", Theme.textSecondary) }
        for f in r.unrecognized { line("• " + f, Theme.textSecondary) }
        return out
    }

    private static let helpText: NSAttributedString = NSAttributedString(string: """
    Come funziona
    • Aggiungi una o più cartelle con i tuoi giochi: archivi .zip/.7z arcade (set FinalBurn Neo o MAME 2003-Plus) \
    e giochi Commodore 64 (.d64, .t64, .prg, .crt, .tap, anche dentro .zip).
    • Console: PlayStation (.cue con i suoi .bin, .chd, .pbp, .m3u per più dischi), \
    NES (.nes), Super Nintendo (.sfc, .smc), Nintendo 64 (.n64, .z64, .v64), Game Boy (.gb, .gbc, .gba), \
    Nintendo DS (.nds), Sega Master System (.sms), Mega Drive (.md, .gen, .smd), Game Gear (.gg). \
    Le cartucce possono stare anche dentro un .zip.
    • Premi SCANSIONA ORA: ARCADE STATION riconosce i giochi, controlla che i file siano completi e se manca un BIOS \
    (es. neogeo.zip va messo nella stessa cartella dei giochi Neo Geo).
    • IMPORTA ROM copia i file scelti nella prima cartella della lista, senza mai sovrascrivere.

    Usa solo giochi che possiedi legalmente o distribuiti gratuitamente.
    """, attributes: [.font: Theme.body(13), .foregroundColor: Theme.textPrimary])

    private func setDetails(_ text: NSAttributedString) {
        detailsText.textStorage?.setAttributedString(text)
        detailsText.scrollToBeginningOfDocument(nil)
    }

    private func updateButtons() {
        let scanning = library.isScanning
        scanButton.isEnabled = !scanning && !library.user.romFolders.isEmpty
        importButton.isEnabled = !scanning && !library.user.romFolders.isEmpty
        removeButton.isEnabled = !scanning && foldersTable.selectedRow >= 0
        revealButton.isEnabled = foldersTable.selectedRow >= 0 || !library.user.romFolders.isEmpty
        addButton.isEnabled = !scanning
        progress.isHidden = !scanning && library.lastReport == nil
    }

    // MARK: Tabella cartelle

    func numberOfRows(in tableView: NSTableView) -> Int { library.user.romFolders.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let path = library.user.romFolders[row]
        let exists = FileManager.default.fileExists(atPath: path)
        let label = Theme.label((exists ? "📁 " : "⚠ ") + path + (exists ? "" : "  (non trovata)"), font: Theme.body(13),
                                color: exists ? Theme.textPrimary : Theme.warning)
        label.translatesAutoresizingMaskIntoConstraints = true
        return label
    }

    func tableViewSelectionDidChange(_ notification: Notification) { updateButtons() }

    // MARK: Azioni

    @objc private func scan() { library.rescan() }

    @objc private func addFolder() {
        guard let window = view.window else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Aggiungi"
        panel.message = "Scegli la cartella che contiene i giochi"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url, let self = self else { return }
            self.library.addRomFolder(url.path)
            self.library.rescan()
        }
    }

    @objc private func removeFolder() {
        let row = foldersTable.selectedRow
        guard row >= 0, row < library.user.romFolders.count else { return }
        library.removeRomFolder(library.user.romFolders[row])
        library.rescan()
    }

    @objc private func reveal() {
        let row = foldersTable.selectedRow
        let folders = library.user.romFolders
        guard !folders.isEmpty else { return }
        let path = folders[row >= 0 && row < folders.count ? row : 0]
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: path)
    }

    @objc private func importRoms() {
        guard let window = view.window, let first = library.user.romFolders.first else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedFileTypes = Array(RomImporter.allowedExtensions)
        panel.prompt = "Importa"
        panel.message = "Scegli i file da copiare in \(first)"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let self = self else { return }
            let urls = panel.urls
            DispatchQueue.global(qos: .userInitiated).async {
                let result = RomImporter.importFiles(urls, into: URL(fileURLWithPath: first, isDirectory: true))
                DispatchQueue.main.async {
                    let alert = NSAlert()
                    alert.messageText = "Importazione completata"
                    var lines = ["Copiati: \(result.copied.count)"]
                    if !result.skippedExisting.isEmpty { lines.append("Già presenti (non sovrascritti): \(result.skippedExisting.count)") }
                    if !result.rejected.isEmpty { lines.append("Ignorati (tipo non supportato): \(result.rejected.joined(separator: ", "))") }
                    if !result.failed.isEmpty { lines.append("Errore di copia: \(result.failed.joined(separator: ", "))") }
                    alert.informativeText = lines.joined(separator: "\n")
                    alert.beginSheetModal(for: window, completionHandler: nil)
                    if !result.copied.isEmpty { self.library.rescan() }
                }
            }
        }
    }

    @objc private func freeGames() {
        guard let window = view.window else { return }
        FreeGames.runInteractive(library: library, window: window) { [weak self] text in
            if !text.isEmpty { self?.progressLabel.stringValue = text }
        }
    }

    @objc private func close() {
        guard let window = view.window else { return }
        window.sheetParent?.endSheet(window)
    }
}
