import AppKit

/// Giochi arcade resi disponibili gratuitamente dai titolari dei diritti tramite mamedev.org
/// (solo uso non commerciale). Vengono scaricati dal sito ufficiale su richiesta dell'utente.
enum FreeGames {
    /// Solo i set verificati come completi con FinalBurn Neo o MAME 2003-Plus
    /// (carpolo e looping di mamedev.org sono versioni più recenti, non compatibili).
    static let sets: [(set: String, title: String)] = [
        ("alienar", "Alien Arena"), ("circus", "Circus"), ("crash", "Crash"),
        ("fax", "FAX"), ("fireone", "Fire One"), ("gridlee", "Gridlee"), ("hardhat", "Hard Hat"),
        ("ripcord", "Rip Cord"), ("robby", "Robby Roto"), ("robotbwl", "Robot Bowl"),
        ("sidetrac", "Side Trak"), ("spectar", "Spectar"), ("starfire", "Star Fire"), ("supertnk", "Super Tank"),
        ("targ", "Targ"), ("teetert", "Teeter Torture"), ("victory", "Victory"),
    ]

    static func url(for set: String) -> URL? { URL(string: "https://www.mamedev.org/roms/\(set)/\(set).zip") }

    struct Result {
        var downloaded: [String] = []
        var alreadyPresent: [String] = []
        var failed: [String] = []
    }

    /// Scarica i giochi nella cartella indicata. Ogni file viene controllato (archivio ZIP valido)
    /// prima di essere spostato nella cartella; i file già presenti non vengono toccati.
    static func download(into folder: URL, progress: @escaping (Int, Int) -> Void, completion: @escaping (Result) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            var result = Result()
            let fm = FileManager.default
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 30
            let session = URLSession(configuration: config)
            for (i, item) in sets.enumerated() {
                DispatchQueue.main.async { progress(i, sets.count) }
                let dst = folder.appendingPathComponent("\(item.set).zip")
                if fm.fileExists(atPath: dst.path) { result.alreadyPresent.append(item.title); continue }
                guard let url = url(for: item.set) else { result.failed.append(item.title); continue }
                let sem = DispatchSemaphore(value: 0)
                var tmp: URL?
                let task = session.downloadTask(with: url) { location, response, _ in
                    if let location = location, (response as? HTTPURLResponse)?.statusCode == 200 {
                        let t = fm.temporaryDirectory.appendingPathComponent("as-\(UUID().uuidString).zip")
                        if (try? fm.moveItem(at: location, to: t)) != nil { tmp = t }
                    }
                    sem.signal()
                }
                task.resume()
                sem.wait()
                if let t = tmp, let entries = try? ZipDirectory(url: t).entries, !entries.isEmpty,
                   (try? fm.moveItem(at: t, to: dst)) != nil {
                    result.downloaded.append(item.title)
                } else {
                    if let t = tmp { try? fm.removeItem(at: t) }
                    result.failed.append(item.title)
                }
            }
            session.finishTasksAndInvalidate()
            DispatchQueue.main.async { progress(sets.count, sets.count); completion(result) }
        }
    }

    /// Flusso completo con conferma dell'uso non commerciale, poi download e nuova scansione.
    static func runInteractive(library: LibraryStore, window: NSWindow, status: @escaping (String) -> Void) {
        let alert = NSAlert()
        alert.messageText = "Scarica \(sets.count) giochi arcade gratuiti"
        alert.informativeText = """
        I titolari dei diritti di questi giochi (Gridlee, Robby Roto, Super Tank e altri) li hanno resi disponibili \
        gratuitamente tramite mamedev.org, il sito ufficiale di MAME, solo per uso non commerciale.

        Verranno scaricati da mamedev.org nella tua cartella ROM.
        """
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Ho capito che queste ROM sono solo per uso non commerciale"
        alert.addButton(withTitle: "Scarica")
        alert.addButton(withTitle: "Annulla")
        alert.beginSheetModal(for: window) { response in
            guard response == .alertFirstButtonReturn else { return }
            guard alert.suppressionButton?.state == .on else {
                let a = NSAlert()
                a.messageText = "Conferma necessaria"
                a.informativeText = "Per scaricare i giochi devi spuntare la casella sull'uso non commerciale."
                a.beginSheetModal(for: window, completionHandler: nil)
                return
            }
            let folder: URL
            if let first = library.user.romFolders.first {
                folder = URL(fileURLWithPath: first, isDirectory: true)
            } else {
                folder = AppPaths.defaultRomFolder
                library.addRomFolder(folder.path)
            }
            download(into: folder, progress: { done, total in
                status(done < total ? "DOWNLOAD GIOCHI GRATUITI \(done + 1)/\(total)…" : "")
            }, completion: { result in
                status("")
                let a = NSAlert()
                a.messageText = result.failed.isEmpty ? "Giochi gratuiti pronti" : "Download completato con qualche errore"
                var lines = ["Scaricati: \(result.downloaded.count)"]
                if !result.alreadyPresent.isEmpty { lines.append("Già presenti: \(result.alreadyPresent.count)") }
                if !result.failed.isEmpty { lines.append("Non riusciti (controlla la connessione): \(result.failed.joined(separator: ", "))") }
                lines.append("\nCartella: \(folder.path)")
                a.informativeText = lines.joined(separator: "\n")
                a.beginSheetModal(for: window, completionHandler: nil)
                library.rescan()
            })
        }
    }
}
