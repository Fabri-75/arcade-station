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

    static func run(library: LibraryStore, launcher: GameLauncher, window: NSWindow?, outputPath: String) {
        setvbuf(stdout, nil, _IOLBF, 0)  // righe subito nel log anche se il processo viene interrotto
        window?.setContentSize(NSSize(width: 1440, height: 900))
        window?.center()

        if let dl = argument("--ci-download") {
            // Usa lo stesso codice di download dell'app, poi scansiona la cartella.
            FreeGames.download(into: URL(fileURLWithPath: dl, isDirectory: true), progress: { _, _ in }) { result in
                print("CI download: scaricati=\(result.downloaded.count) presenti=\(result.alreadyPresent.count) falliti=\(result.failed) errore=\(result.lastError ?? "-")")
                scanAndShoot(romDir: dl, library: library, launcher: launcher, window: window, outputPath: outputPath)
            }
        } else if let romDir = argument("--ci-romdir") {
            scanAndShoot(romDir: romDir, library: library, launcher: launcher, window: window, outputPath: outputPath)
        } else {
            library.loadPreviewCatalog()
            if let first = library.games.first { library.toggleFavorite(first) }
            selectAndShoot(library: library, window: window, outputPath: outputPath, select: 1, cleanup: true)
        }
    }

    private static func scanAndShoot(romDir: String, library: LibraryStore, launcher: GameLauncher, window: NSWindow?, outputPath: String) {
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
                for g in library.games { print("CI gioco: \(g.setName ?? g.id) | \(g.title) | \(g.year ?? "-") | \(g.genre.rawValue) | \(g.emulator.rawValue) | \(g.status.rawValue) | opzioni=\(g.emulatorOptions ?? [:])") }
                if let list = argument("--ci-play"), let shots = argument("--ci-play-dir") {
                    let wanted = list.split(separator: ",").map(String.init)
                    let games = wanted.compactMap { w in library.games.first { $0.setName == w || $0.title == w || ($0.romPath ?? "").hasSuffix("/" + w) } }
                    print("CI gioco da avviare: \(games.map { $0.title })")
                    playSequentially(games, launcher: launcher, shotsDir: shots) {
                        // Prova del pulsante "Chiudi il gioco": avvio normale, chiusura dopo 10 s.
                        guard let g = games.first else {
                            selectAndShoot(library: library, window: window, outputPath: outputPath, select: 0, cleanup: false); return
                        }
                        GameSettings.videoFilter = .none
                        launcher.launch(g) { outcome in
                            print("CI chiusura: \(g.title) codice=\(outcome.exitCode) durata=\(Int(outcome.duration))s errore=\(outcome.error ?? "-")")
                            let flog = (try? String(contentsOf: RetroArchConfig.lastLogFile, encoding: .utf8)) ?? ""
                            print("CI filtro cambiato: " + flog.split(separator: "\n").filter { $0.contains("Shader") || $0.contains("SET_SHADER") || $0.contains("nitido") || $0.contains("morbido") || $0.contains("GLSL") && $0.contains("rror") }.prefix(6).joined(separator: " | "))
                            // Fase 8: stato e screenshot salvati durante la partita, poi ripresa dallo stato.
                            let states = SaveData.states(for: g)
                            let shotList = SaveData.screenshots(for: g)
                            print("CI salvataggi: stati=\(states.map { $0.slot }) miniatura=\(states.first?.thumbnail != nil) screenshot=\(shotList.count)")
                            guard let slot = states.first?.slot else {
                                selectAndShoot(library: library, window: window, outputPath: outputPath, select: 0, cleanup: false); return
                            }
                            launcher.launch(g, extraArguments: ["--entryslot", "\(slot)", "--max-frames=300"]) { o in
                                let log = (try? String(contentsOf: RetroArchConfig.lastLogFile, encoding: .utf8)) ?? ""
                                let line = log.split(separator: "\n").first { $0.contains("[State]") && $0.localizedCaseInsensitiveContains("entry") }
                                print("CI ripresa: slot=\(slot) codice=\(o.exitCode) log=\(line.map(String.init) ?? "nessuna riga [State] entry")")
                                testFilters(Array(GameSettings.VideoFilter.concrete.dropFirst()), game: g, launcher: launcher, shotsDir: shots) {
                                    GameSettings.videoFilter = .none
                                    selectAndShoot(library: library, window: window, outputPath: outputPath, select: 0, cleanup: false)
                                }
                            }
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                            print("CI filtro durante il gioco: SHARE + R2")
                            launcher.cycleFilter()
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
                            print("CI comandi: SAVE_STATE e SCREENSHOT")
                            RetroArchCommand.send("SAVE_STATE")
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { RetroArchCommand.send("SCREENSHOT") }
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
                            print("CI chiusura: il velo 'in gioco' è \(launcher.isRunning ? "attivo" : "NON attivo"), invio chiusura")
                            launcher.stop()
                        }
                    }
                } else {
                    selectAndShoot(library: library, window: window, outputPath: outputPath, select: 0, cleanup: false)
                }
            }
    }

    /// Avvia ogni gioco con il vero GameLauncher, per ~25 secondi, con screenshot finale di RetroArch.
    private static func playSequentially(_ games: [Game], launcher: GameLauncher, shotsDir: String, done: @escaping () -> Void) {
        guard let game = games.first else { done(); return }
        let isConsole = game.system.consoleEmulator != nil
        let name = (game.setName ?? (isConsole ? "console-" + game.system.rawValue : "c64-" + game.title)).replacingOccurrences(of: " ", with: "_")
        let args = ["--max-frames=\(isConsole ? 720 : 1500)", "--max-frames-ss", "--max-frames-ss-path=\(shotsDir)/\(name).png"]
        GameSettings.videoFilter = .none
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { RetroArchCommand.send("SAVE_STATE") }
        // Prova del ponte controller: per il C64 si "preme" il fuoco del giocatore 1 dal 12° secondo.
        var padTimer: Timer?
        if game.platform == .c64 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 12) {
                print("CI controller: invio FUOCO (RetroPad B) al gamepad di rete")
                padTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                    ControllerBridge.send(user: 0, id: ControllerBridge.Pad.b.rawValue, pressed: true)
                }
            }
        }
        launcher.launch(game, extraArguments: args) { outcome in
            padTimer?.invalidate()
            print("CI partita: \(game.title) [\(game.system.rawValue)] core=\(game.emulator.rawValue) codice=\(outcome.exitCode) durata=\(Int(outcome.duration))s errore=\(outcome.error ?? "-")")
            let log = (try? String(contentsOf: RetroArchConfig.lastLogFile, encoding: .utf8)) ?? ""
            if isConsole {
                let keys = ["ERROR", "Failed", "[Content]", "Saving state", "[Core] Loading", "Geometry"]
                let lines = log.split(separator: "\n").filter { l in keys.contains { l.contains($0) } }.prefix(6).map { String($0.prefix(200)) }
                print("CI console \(game.system.rawValue): " + lines.joined(separator: " | "))
            }
            let shaderLines = log.split(separator: "\n").filter { $0.contains("[Shaders]") || $0.contains("[GLSL]") && $0.contains("rror") }
            print("CI shader: \(game.title): " + (shaderLines.prefix(3).joined(separator: " | ")))
            playSequentially(Array(games.dropFirst()), launcher: launcher, shotsDir: shotsDir, done: done)
        }
    }

    /// Fase 8: una breve partita per ogni filtro video, con tempo misurato e screenshot.
    private static func testFilters(_ filters: [GameSettings.VideoFilter], game: Game, launcher: GameLauncher,
                                    shotsDir: String, done: @escaping () -> Void) {
        guard let f = filters.first else { done(); return }
        GameSettings.videoFilter = f
        var finished = false
        launcher.launch(game, extraArguments: ["--max-frames=240", "--max-frames-ss",
                                               "--max-frames-ss-path=\(shotsDir)/filter-\(f.rawValue).png"]) { o in
            finished = true
            let log = (try? String(contentsOf: RetroArchConfig.lastLogFile, encoding: .utf8)) ?? ""
            let lines = log.split(separator: "\n").filter { $0.contains("[Shaders]") || ($0.contains("GLSL") && $0.localizedCaseInsensitiveContains("error")) }
            print("CI filtro \(f.rawValue): codice=\(o.exitCode) durata=\(Int(o.duration))s fps≈\(o.duration > 0 ? Int(240 / o.duration) : 0) | "
                  + lines.prefix(2).joined(separator: " | "))
            testFilters(Array(filters.dropFirst()), game: game, launcher: launcher, shotsDir: shotsDir, done: done)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 45) {
            if !finished { print("CI filtro \(f.rawValue): oltre 45 s, chiudo"); launcher.stop() }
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
            let finish = {
                if argument("--ci-play") != nil { print("CI DIAGNOSTICA INIZIO\n" + Diagnostics.report() + "\nCI DIAGNOSTICA FINE") }
                if cleanup { library.clearPreviewCatalog() }
                library.saveNow()
                exit(ok ? 0 : 1)
            }
            guard let controlsPath = argument("--ci-controls-shot"), let app = NSApp.delegate as? AppDelegate else { finish(); return }
            // Finestra "Configura tasti" sul gioco selezionato, con un profilo picchiaduro di prova.
            app.openControllerConfig(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                let w = NSApp.windows.first { $0.title == "Configura tasti del controller" }
                let shot = w.map { capture($0, to: controlsPath) } ?? false
                print(shot ? "CI screenshot tasti salvato: \(controlsPath)" : "CI screenshot tasti FALLITO")
                guard let settingsPath = argument("--ci-settings-shot") else { finish(); return }
                w?.close()
                app.openGameSettings(nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    let sw = NSApp.windows.first { $0.title == "Impostazioni di gioco" }
                    let ok2 = sw.map { capture($0, to: settingsPath) } ?? false
                    print(ok2 ? "CI screenshot impostazioni salvato: \(settingsPath)" : "CI screenshot impostazioni FALLITO")
                    finish()
                }
            }
        }
    }

    private static func capture(_ window: NSWindow, to path: String) -> Bool {
        guard let cg = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(window.windowNumber),
                                               [.boundsIgnoreFraming, .bestResolution]) else { return false }
        guard let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: URL(fileURLWithPath: path))) != nil
    }

    private static func findCollectionView(in view: NSView?) -> NSCollectionView? {
        guard let view = view else { return nil }
        if let cv = view as? NSCollectionView { return cv }
        for sub in view.subviews { if let f = findCollectionView(in: sub) { return f } }
        return nil
    }
}
