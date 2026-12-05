import AppKit

/// Solo per la verifica automatica (GitHub Actions):
///   ArcadeStation --ci-screenshot out.png                    → interfaccia con dati di anteprima
///   ArcadeStation --ci-screenshot out.png --ci-romdir <dir>  → scansione reale di <dir> col catalogo incluso
/// Fotografa la propria finestra e chiude l'app.
enum CIScreenshot {
    static func argument(_ name: String) -> String? {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static func requestedPath() -> String? { argument("--ci-screenshot") }

    static func run(library: LibraryStore, window: NSWindow?, outputPath: String) {
        window?.setContentSize(NSSize(width: 1440, height: 900))
        window?.center()

        if let dl = argument("--ci-download") {
            // Usa lo stesso codice di download dell'app, poi scansiona la cartella.
            FreeGames.download(into: URL(fileURLWithPath: dl, isDirectory: true), progress: { _, _ in }) { result in
                print("CI download: scaricati=\(result.downloaded.count) presenti=\(result.alreadyPresent.count) falliti=\(result.failed) errore=\(result.lastError ?? "-")")
                scanAndShoot(romDir: dl, library: library, window: window, outputPath: outputPath)
            }
        } else if let romDir = argument("--ci-romdir") {
            scanAndShoot(romDir: romDir, library: library, window: window, outputPath: outputPath)
        } else {
            library.loadPreviewCatalog()
            if let first = library.games.first { library.toggleFavorite(first) }
            selectAndShoot(library: library, window: window, outputPath: outputPath, select: 1, cleanup: true)
        }
    }

    private static func scanAndShoot(romDir: String, library: LibraryStore, window: NSWindow?, outputPath: String) {
            do {
                let catalog = try GameCatalog.loadBundled()
                print("CI catalogo: fbneo=\(catalog.fbneo.count) mame=\(catalog.mame.count) c64=\(catalog.c64.count)")
            } catch {
                print("CI catalogo ERRORE: \(error)")
            }
            library.clearPreviewCatalog()
            library.setRomFolders([romDir])
            let start = Date()
            library.rescan { report in
                let r = report ?? ScanReport()
                print(String(format: "CI scansione in %.2fs: pronti=%d incompleti=%d senzaBIOS=%d nonverificabili=%d nonriconosciuti=%d",
                             Date().timeIntervalSince(start), r.playable, r.incomplete, r.missingBios, r.unverified, r.unrecognized.count))
                for g in library.games { print("CI gioco: \(g.setName ?? g.id) | \(g.title) | \(g.year ?? "-") | \(g.genre.rawValue) | \(g.emulator.rawValue) | \(g.status.rawValue)") }
                selectAndShoot(library: library, window: window, outputPath: outputPath, select: 0, cleanup: false)
            }
    }

    private static func selectAndShoot(library: LibraryStore, window: NSWindow?, outputPath: String, select: Int, cleanup: Bool) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            if let cv = findCollectionView(in: window?.contentView), cv.numberOfItems(inSection: 0) > select {
                let ip = IndexPath(item: select, section: 0)
                cv.selectItems(at: [ip], scrollPosition: [])
                cv.delegate?.collectionView?(cv, didSelectItemsAt: [ip])
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            var ok = false
            if let window = window,
               let cg = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(window.windowNumber),
                                                [.boundsIgnoreFraming, .bestResolution]) {
                let rep = NSBitmapImageRep(cgImage: cg)
                if let png = rep.representation(using: .png, properties: [:]) {
                    ok = (try? png.write(to: URL(fileURLWithPath: outputPath))) != nil
                }
            }
            print(ok ? "CI screenshot salvato: \(outputPath)" : "CI screenshot FALLITO")
            if cleanup { library.clearPreviewCatalog() }
            library.saveNow()
            exit(ok ? 0 : 1)
        }
    }

    private static func findCollectionView(in view: NSView?) -> NSCollectionView? {
        guard let view = view else { return nil }
        if let cv = view as? NSCollectionView { return cv }
        for sub in view.subviews { if let f = findCollectionView(in: sub) { return f } }
        return nil
    }
}
