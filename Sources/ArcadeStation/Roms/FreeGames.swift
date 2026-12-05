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
        var lastError: String?
    }

    /// Scarica i giochi nella cartella indicata. Ogni file viene controllato (archivio ZIP valido)
    /// prima di essere spostato nella cartella; i file già presenti non vengono toccati.
    /// Se il download di sistema (URLSession) fallisce, riprova con /usr/bin/curl.
    static func download(into folder: URL, progress: @escaping (Int, Int) -> Void, completion: @escaping (Result) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            var result = Result()
            let fm = FileManager.default
            do {
                try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            } catch {
                AppLog.write("Giochi gratuiti: impossibile creare \(folder.path): \(error.localizedDescription)")
                result.failed = sets.map { $0.title }
                result.lastError = "Impossibile creare la cartella \(folder.path): \(error.localizedDescription)"
                DispatchQueue.main.async { completion(result) }
                return
            }
            AppLog.write("Giochi gratuiti: download in \(folder.path)")
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 30
            let session = URLSession(configuration: config)
            for (i, item) in sets.enumerated() {
                DispatchQueue.main.async { progress(i, sets.count) }
                let dst = folder.appendingPathComponent("\(item.set).zip")
                if fm.fileExists(atPath: dst.path) { result.alreadyPresent.append(item.title); continue }
                guard let url = url(for: item.set) else { result.failed.append(item.title); continue }
                let tmp = fm.temporaryDirectory.appendingPathComponent("as-\(UUID().uuidString).zip")
                var error = fetchWithURLSession(session, url: url, to: tmp)
                if let e = error {
                    AppLog.write("Giochi gratuiti: \(item.set) URLSession fallito (\(e)), provo con curl")
                    error = fetchWithCurl(url: url, to: tmp)
                }
                if error == nil, let entries = try? ZipDirectory(url: tmp).entries, !entries.isEmpty {
                    do {
                        try fm.moveItem(at: tmp, to: dst)
                        result.downloaded.append(item.title)
                        continue
                    } catch let e {
                        error = "spostamento fallito: \(e.localizedDescription)"
                    }
                } else if error == nil {
                    error = "il file scaricato non è un archivio ZIP valido"
                }
                try? fm.removeItem(at: tmp)
                AppLog.write("Giochi gratuiti: \(item.set) NON scaricato: \(error ?? "?")")
                result.failed.append(item.title)
                result.lastError = error
            }
            session.finishTasksAndInvalidate()
            AppLog.write("Giochi gratuiti: scaricati \(result.downloaded.count), presenti \(result.alreadyPresent.count), falliti \(result.failed.count)")
            DispatchQueue.main.async { progress(sets.count, sets.count); completion(result) }
        }
    }

    /// Restituisce nil se riuscito, altrimenti la descrizione dell'errore.
    private static func fetchWithURLSession(_ session: URLSession, url: URL, to dst: URL) -> String? {
        let sem = DispatchSemaphore(value: 0)
        var failure: String? = "nessuna risposta"
        let task = session.downloadTask(with: url) { location, response, error in
            defer { sem.signal() }
            if let error = error { failure = error.localizedDescription; return }
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200, let location = location else { failure = "HTTP \(code)"; return }
            do { try FileManager.default.moveItem(at: location, to: dst); failure = nil }
            catch { failure = error.localizedDescription }
        }
        task.resume()
        if sem.wait(timeout: .now() + 60) == .timedOut { task.cancel(); return "timeout" }
        return failure
    }

    private static func fetchWithCurl(url: URL, to dst: URL) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
        p.arguments = ["-sSfL", "--max-time", "60", "-o", dst.path, url.absoluteString]
        let err = Pipe()
        p.standardError = err
        do { try p.run() } catch { return "curl non avviabile: \(error.localizedDescription)" }
        p.waitUntilExit()
        if p.terminationStatus == 0 { return nil }
        let msg = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return "curl codice \(p.terminationStatus): \(msg.trimmingCharacters(in: .whitespacesAndNewlines))"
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
                if !result.failed.isEmpty {
                    lines.append("Non riusciti: \(result.failed.count)")
                    if let e = result.lastError { lines.append("Errore: \(e)") }
                    lines.append("Dettagli nel registro: menu Aiuto → Mostra registro.")
                }
                lines.append("\nCartella: \(folder.path)")
                a.informativeText = lines.joined(separator: "\n")
                a.beginSheetModal(for: window, completionHandler: nil)
                library.rescan { report in
                    guard let r = report, r.playable == 0, !result.downloaded.isEmpty || !result.alreadyPresent.isEmpty else { return }
                    let w = NSAlert()
                    w.messageText = "I giochi sono stati scaricati ma non riconosciuti"
                    w.informativeText = (library.catalogError ?? "Controlla ⚙ ROM per i dettagli della scansione.")
                        + "\n\nDettagli nel registro: menu Aiuto → Mostra registro."
                    w.runModal()
                }
            })
        }
    }
}
