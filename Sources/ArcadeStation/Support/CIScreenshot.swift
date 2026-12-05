import AppKit

/// Solo per la verifica automatica (GitHub Actions):
/// `ArcadeStation --ci-screenshot /percorso/out.png` carica i dati di anteprima in una
/// cartella dati temporanea, fotografa la propria finestra e chiude l'app.
enum CIScreenshot {
    static func requestedPath() -> String? {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--ci-screenshot"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static func run(library: LibraryStore, window: NSWindow?, outputPath: String) {
        library.loadPreviewCatalog()
        if let first = library.games.first { library.toggleFavorite(first) }
        window?.setContentSize(NSSize(width: 1440, height: 900))
        window?.center()

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            // Seleziona la seconda card per mostrare anche la scheda gioco.
            if let cv = findCollectionView(in: window?.contentView), cv.numberOfItems(inSection: 0) > 1 {
                let ip = IndexPath(item: 1, section: 0)
                cv.selectItems(at: [ip], scrollPosition: [])
                cv.delegate?.collectionView?(cv, didSelectItemsAt: [ip])
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            if let cv = findCollectionView(in: window?.contentView), let fl = cv.collectionViewLayout as? NSCollectionViewFlowLayout {
                let xs = (0..<min(5, cv.numberOfItems(inSection: 0))).compactMap { cv.layoutAttributesForItem(at: IndexPath(item: $0, section: 0))?.frame.minX }
                print("DIAG window=\(window?.frame.size ?? .zero) cv=\(cv.bounds.size) frame=\(cv.frame.size) scroll=\(cv.enclosingScrollView?.contentSize ?? .zero) item=\(fl.itemSize) inset=\(fl.sectionInset.left),\(fl.sectionInset.right) xs=\(xs) scale=\(window?.backingScaleFactor ?? 0)")
            }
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
            library.clearPreviewCatalog()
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
