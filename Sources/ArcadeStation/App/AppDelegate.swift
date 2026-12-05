import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindowController: MainWindowController?
    let library = LibraryStore()
    let controllers = ControllerMonitor()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
        NSApp.mainMenu = MainMenuBuilder.build()
        let info = ProcessInfo.processInfo
        AppLog.write("Avvio ARCADE STATION \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "?") su macOS \(info.operatingSystemVersionString), bundle \(Bundle.main.bundlePath)")
        library.load()
        controllers.start()

        let wc = MainWindowController(library: library, controllers: controllers)
        mainWindowController = wc
        wc.showWindow(nil)
        wc.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        if let path = CIScreenshot.requestedPath() {
            CIScreenshot.run(library: library, window: wc.window, outputPath: path)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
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
