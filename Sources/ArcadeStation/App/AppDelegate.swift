import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindowController: MainWindowController?
    let library = LibraryStore()
    let controllers = ControllerMonitor()
    let launcher = GameLauncher()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
        NSApp.mainMenu = MainMenuBuilder.build()
        let info = ProcessInfo.processInfo
        AppLog.write("Avvio ARCADE STATION \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "?") su macOS \(info.operatingSystemVersionString), bundle \(Bundle.main.bundlePath)")
        library.load()
        controllers.start()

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
    @objc func chooseQuitCombo(_ sender: NSMenuItem) {
        if let c = ControllerSettings.QuitCombo(rawValue: sender.tag) {
            ControllerSettings.quitCombo = c
            AppLog.write("Controller: uscita dal gioco con \(c.title)")
        }
    }

    @objc func chooseControllerDriver(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let d = ControllerSettings.Driver(rawValue: raw) {
            ControllerSettings.driver = d
            AppLog.write("Controller: driver \(d.rawValue)")
        }
    }

    @objc func showControllerHelp(_ sender: Any?) {
        let a = NSAlert()
        a.messageText = "DualShock 4"
        a.informativeText = """
        Collegamento USB: basta il cavo.
        Bluetooth: tieni premuti SHARE + PS finché la barra luminosa lampeggia, poi in Preferenze di Sistema → Bluetooth scegli "Wireless Controller" e premi Connetti.

        Nei giochi arcade:
        • Croce, Cerchio, Quadrato, Triangolo, L1, R1: pulsanti di gioco
        • SHARE: gettone (Insert Coin)
        • OPTIONS: Start
        • \(ControllerSettings.quitCombo.title): esci e torna alla libreria
        • L3 + R3: menu di RetroArch

        Controller collegati ora: \(GameLauncher.connectedControllers())

        Se il pad non risponde nel gioco, prova Controller → Driver → Alternativo – HID.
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

    @objc func focusSearch(_ sender: Any?) {
        mainWindowController?.libraryViewController.focusSearch()
    }

    @objc func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(chooseQuitCombo(_:)) {
            item.state = item.tag == ControllerSettings.quitCombo.rawValue ? .on : .off
        } else if item.action == #selector(chooseControllerDriver(_:)) {
            item.state = (item.representedObject as? String) == ControllerSettings.driver.rawValue ? .on : .off
        }
        return true
    }
}

extension AppDelegate: NSMenuItemValidation {}
