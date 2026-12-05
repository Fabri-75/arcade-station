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
}
