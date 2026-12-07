import AppKit

/// Costruisce la barra dei menu in codice (nessun file .xib/.storyboard).
enum MainMenuBuilder {
    static func build() -> NSMenu {
        let main = NSMenu()

        // Menu applicazione
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Informazioni su ARCADE STATION",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Impostazioni di gioco…", action: #selector(AppDelegate.openGameSettings(_:)), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Nascondi ARCADE STATION", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Esci da ARCADE STATION", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        // Libreria
        let libItem = NSMenuItem()
        let libMenu = NSMenu(title: "Libreria")
        libMenu.addItem(withTitle: "Aggiungi cartella giochi…", action: #selector(AppDelegate.chooseRomFolder(_:)), keyEquivalent: "o")
        libMenu.addItem(withTitle: "Gestione ROM…", action: #selector(AppDelegate.openRomManager(_:)), keyEquivalent: "g")
        libMenu.addItem(withTitle: "Aggiorna libreria", action: #selector(AppDelegate.rescanLibrary(_:)), keyEquivalent: "r")
        libMenu.addItem(withTitle: "Scarica giochi gratuiti (mamedev.org)…", action: #selector(AppDelegate.downloadFreeGames(_:)), keyEquivalent: "")
        libMenu.addItem(withTitle: "Cerca", action: #selector(AppDelegate.focusSearch(_:)), keyEquivalent: "f")
        libMenu.addItem(.separator())
        libMenu.addItem(withTitle: "Rimuovi il gioco selezionato… (tasto Cancella)", action: #selector(AppDelegate.removeSelectedGame(_:)), keyEquivalent: "")
        libMenu.addItem(withTitle: "Mostra di nuovo i giochi nascosti", action: #selector(AppDelegate.unhideGames(_:)), keyEquivalent: "")
        libItem.submenu = libMenu
        main.addItem(libItem)

        // Modifica (necessario per copia/incolla nel campo di ricerca)
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Modifica")
        editMenu.addItem(withTitle: "Taglia", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copia", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Incolla", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Seleziona tutto", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        main.addItem(editItem)

        // Vista
        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "Vista")
        let fs = NSMenuItem(title: "Schermo intero", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fs.keyEquivalentModifierMask = [.command, .control]
        viewMenu.addItem(fs)
        viewItem.submenu = viewMenu
        main.addItem(viewItem)

        // Controller
        let padItem = NSMenuItem()
        let padMenu = NSMenu(title: "Controller")
        padMenu.addItem(withTitle: "Configura tasti…", action: #selector(AppDelegate.openControllerConfig(_:)), keyEquivalent: "k")
        padMenu.addItem(.separator())
        padMenu.addItem(withTitle: "Uscita dal gioco con il controller:", action: nil, keyEquivalent: "")
        for combo in ControllerSettings.QuitCombo.allCases {
            let it = NSMenuItem(title: "   " + combo.title, action: #selector(AppDelegate.chooseQuitCombo(_:)), keyEquivalent: "")
            it.tag = combo.rawValue
            padMenu.addItem(it)
        }
        padMenu.addItem(.separator())
        padMenu.addItem(withTitle: "Come usare il DualShock 4…", action: #selector(AppDelegate.showControllerHelp(_:)), keyEquivalent: "")
        padItem.submenu = padMenu
        main.addItem(padItem)

        // Sviluppo (solo fase di test interfaccia)
        let devItem = NSMenuItem()
        let devMenu = NSMenu(title: "Sviluppo")
        devMenu.addItem(withTitle: "Carica dati di anteprima interfaccia", action: #selector(AppDelegate.loadPreviewData(_:)), keyEquivalent: "")
        devMenu.addItem(withTitle: "Rimuovi dati di anteprima", action: #selector(AppDelegate.clearPreviewData(_:)), keyEquivalent: "")
        devItem.submenu = devMenu
        main.addItem(devItem)

        // Aiuto
        let helpItem = NSMenuItem()
        let helpMenu = NSMenu(title: "Aiuto")
        helpMenu.addItem(withTitle: "Copia diagnostica per l'assistenza", action: #selector(AppDelegate.copyDiagnostics(_:)), keyEquivalent: "")
        helpMenu.addItem(.separator())
        helpMenu.addItem(withTitle: "Mostra registro", action: #selector(AppDelegate.showLog(_:)), keyEquivalent: "")
        helpMenu.addItem(withTitle: "Mostra registro emulatore (ultima partita)", action: #selector(AppDelegate.showEmulatorLog(_:)), keyEquivalent: "")
        helpMenu.addItem(withTitle: "Apri cartella screenshot e salvataggi", action: #selector(AppDelegate.showDataFolder(_:)), keyEquivalent: "")
        helpItem.submenu = helpMenu

        // Finestra
        let winItem = NSMenuItem()
        let winMenu = NSMenu(title: "Finestra")
        winMenu.addItem(withTitle: "Riduci", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winItem.submenu = winMenu
        main.addItem(winItem)
        NSApp.windowsMenu = winMenu
        main.addItem(helpItem)
        NSApp.helpMenu = helpMenu

        return main
    }
}
