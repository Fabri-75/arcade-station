import AppKit

final class MainWindowController: NSWindowController, NSWindowDelegate {
    let libraryViewController: LibraryViewController

    init(library: LibraryStore, controllers: ControllerMonitor, launcher: GameLauncher) {
        libraryViewController = LibraryViewController(library: library, controllers: controllers, launcher: launcher)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1400, height: 860),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "ARCADE STATION"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = Theme.background
        window.minSize = NSSize(width: 1100, height: 700)
        window.collectionBehavior = [.fullScreenPrimary]
        window.contentViewController = libraryViewController
        window.setFrameAutosaveName("ArcadeStationMain")
        if !window.setFrameUsingName("ArcadeStationMain") { window.center() }
        super.init(window: window)
        window.delegate = self
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non supportato") }
}
