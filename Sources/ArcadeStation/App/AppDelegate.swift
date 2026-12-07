import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindowController: MainWindowController?
    let library = LibraryStore()
    let controllers = ControllerMonitor()
    let launcher = GameLauncher()
    lazy var controllerBridge = ControllerBridge(launcher: launcher)

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
        NSApp.mainMenu = MainMenuBuilder.build()
        let info = ProcessInfo.processInfo
        AppLog.write("Avvio ARCADE STATION \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "?") su macOS \(info.operatingSystemVersionString), bundle \(Bundle.main.bundlePath)")
        library.load()
        controllers.start()
        controllerBridge.start()

        // Prepara l'emulatore in background (copia la prima volta o dopo un aggiornamento).
        DispatchQueue.global(qos: .utility).async {
            do { try EmulatorInstaller.ensureInstalled() } catch { AppLog.write("Emulatore: \(error.localizedDescription)") }
        }

        let wc = MainWindowController(library: library, controllers: controllers, launcher: launcher)
        mainWindowController = wc
        wc.showWindow(nil)
        wc.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        if let path = CIScreenshot.requestedPath() {
            CIScreenshot.run(library: library, launcher: launcher, window: wc.window, outputPath: path)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        launcher.stop()
        library.saveNow()
    }

    // MARK: - Azioni di menu

    @objc func chooseRomFolder(_ sender: Any?) {
        mainWindowController?.libraryViewController.chooseRomFolder()
    }

    @objc func openRomManager(_ sender: Any?) {
        mainWindowController?.libraryViewController.openRomManager()
    }

    @objc func showLog(_ sender: Any?) { AppLog.reveal() }
    @objc func copyDiagnostics(_ sender: Any?) { Diagnostics.copyToPasteboard() }
    private var controllerConfig: ControllerConfigWindowController?
    private var gameSettings: GameSettingsWindowController?
    private var saveBrowser: SaveBrowserWindowController?

    @objc func openGameSettings(_ sender: Any?) {
        if gameSettings == nil { gameSettings = GameSettingsWindowController() }
        gameSettings?.show()
    }

    func openSaveBrowser(for game: Game, onResume: @escaping (Game, Int) -> Void) {
        if saveBrowser == nil { saveBrowser = SaveBrowserWindowController() }
        saveBrowser?.show(for: game, onResume: onResume)
    }

    @objc func openControllerConfig(_ sender: Any?) {
        openControllerConfig(for: mainWindowController?.libraryViewController.selectedGame)
    }

    func openControllerConfig(for game: Game?) {
        if controllerConfig == nil { controllerConfig = ControllerConfigWindowController() }
        controllerConfig?.show(for: game)
    }

    @objc func chooseQuitCombo(_ sender: NSMenuItem) {
        if let c = ControllerSettings.QuitCombo(rawValue: sender.tag) {
            ControllerSettings.quitCombo = c
            AppLog.write("Controller: uscita dal gioco con \(c.title)")
        }
    }

    @objc func showControllerHelp(_ sender: Any?) {
        let a = NSAlert()
        a.messageText = "DualShock 4"
        a.informativeText = """
        Collegamento USB: basta il cavo.
        Bluetooth: tieni premuti SHARE + PS finché la barra luminosa lampeggia, poi in Preferenze di Sistema → Bluetooth scegli "Wireless Controller" e premi Connetti.

        Nei giochi (arcade e console):
        • Croce, Cerchio, Quadrato, Triangolo, L1, R1: pulsanti di gioco
        • SHARE: gettone (Insert Coin)
        • OPTIONS: Start
        • \(ControllerSettings.quitCombo.title): esci e torna alla libreria
        • R3 (premi la levetta destra): salva lo stato
        • L3 (premi la levetta sinistra): carica l'ultimo stato
        • Touchpad (premi la parte centrale): pausa / riprendi · tastiera: P
        • SHARE + R2: cambia il filtro video (la scelta resta per quel sistema)
        • Levetta sinistra: come le frecce (nel Nintendo 64 è la levetta analogica)

        Controller collegati ora: \(GameLauncher.connectedControllers())

        Il primo controller collegato è il giocatore 1, il secondo il giocatore 2.
        """
        a.runModal()
    }

    @objc func showEmulatorLog(_ sender: Any?) { NSWorkspace.shared.open(RetroArchConfig.lastLogFile) }
    @objc func showDataFolder(_ sender: Any?) { NSWorkspace.shared.open(AppPaths.supportDirectory) }

    @objc func downloadFreeGames(_ sender: Any?) {
        mainWindowController?.libraryViewController.downloadFreeGames()
    }

    @objc func rescanLibrary(_ sender: Any?) {
        library.rescan()
    }

    @objc func loadPreviewData(_ sender: Any?) {
        library.loadPreviewCatalog()
    }

    @objc func clearPreviewData(_ sender: Any?) {
        library.clearPreviewCatalog()
    }

    @objc func removeSelectedGame(_ sender: Any?) {
        mainWindowController?.libraryViewController.removeSelectedGame()
    }

    @objc func unhideGames(_ sender: Any?) {
        let n = library.hiddenCount
        let a = NSAlert()
        if n == 0 {
            a.messageText = "Nessun gioco nascosto"
            a.informativeText = "Tutti i giochi trovati nelle cartelle sono già nella collezione."
            a.runModal(); return
        }
        a.messageText = "Rimettere nella collezione \(n) \(n == 1 ? "gioco nascosto" : "giochi nascosti")?"
        a.informativeText = "La libreria verrà aggiornata con una nuova scansione delle cartelle."
        a.addButton(withTitle: "Mostra di nuovo")
        a.addButton(withTitle: "Annulla")
        if a.runModal() == .alertFirstButtonReturn { library.unhideAll() }
    }

    @objc func focusSearch(_ sender: Any?) {
        mainWindowController?.libraryViewController.focusSearch()
    }

    @objc func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(removeSelectedGame(_:)) {
            return mainWindowController?.libraryViewController.selectedGame != nil
        }
        if item.action == #selector(chooseQuitCombo(_:)) {
            item.state = item.tag == ControllerSettings.quitCombo.rawValue ? .on : .off
        }
        return true
    }
}

extension AppDelegate: NSMenuItemValidation {}
