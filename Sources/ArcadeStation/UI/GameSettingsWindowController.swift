import AppKit

/// Impostazioni di gioco: filtro video (CRT/scanline), schermo, volume, scorciatoie dal pad.
final class GameSettingsWindowController: NSWindowController {
    private let filterPopup = NSPopUpButton()
    private let integerCheck = NSButton(checkboxWithTitle: "Pixel perfetti (ingrandimento per multipli interi, con bordi neri)",
                                        target: nil, action: nil)
    private let volumeSlider = NSSlider(value: 100, minValue: 0, maxValue: 100, target: nil, action: nil)
    private let volumeLabel = Theme.label("", font: Theme.display(13), color: Theme.neonYellow)
    private let ps1Popup = NSPopUpButton()
    private let ps1Info = Theme.label("", font: Theme.body(11), color: Theme.textSecondary)
    private let shortcutsCheck = NSButton(checkboxWithTitle: "Scorciatoie dal controller con SHARE tenuto premuto", target: nil, action: nil)

    convenience init() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 660, height: 760),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "Impostazioni di gioco"
        w.appearance = NSAppearance(named: .darkAqua)
        w.backgroundColor = Theme.background
        w.isReleasedWhenClosed = false
        self.init(window: w)
        buildUI()
    }

    func show() {
        refresh()
        window?.center()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    private func buildUI() {
        guard let content = window?.contentView else { return }
        let title = Theme.label("IMPOSTAZIONI DI GIOCO", font: Theme.display(18), color: Theme.neonPink)

        let videoHead = Theme.label("VIDEO", font: Theme.display(13), color: Theme.neonCyan)
        let filterLabel = Theme.label("Filtro:", font: Theme.body(13, weight: .semibold))
        filterPopup.translatesAutoresizingMaskIntoConstraints = false
        for f in GameSettings.VideoFilter.allCases { filterPopup.addItem(withTitle: f.title) }
        filterPopup.target = self
        filterPopup.action = #selector(changed)
        let filterInfo = Theme.label("Automatico: CRT leggero per arcade, C64, NES, SNES e Sega; Morbido per PS1, N64 e portatili. Durante il gioco SHARE + R2 "
                                     + "passa al filtro successivo e la scelta resta per quel sistema. \"Morbido\" ammorbidisce i pixel. Scanline e CRT imitano lo schermo dei cabinati. \"CRT con schermo curvo\" e \"maschera a fosfori\" "
                                     + "sono i più pesanti: se un gioco rallenta, scegli \"CRT leggero\" o \"Scanline\".",
                                     font: Theme.body(11), color: Theme.textSecondary)
        filterInfo.lineBreakMode = .byWordWrapping
        filterInfo.preferredMaxLayoutWidth = 500
        integerCheck.target = self
        integerCheck.action = #selector(changed)
        let ps1Label = Theme.label("PlayStation:", font: Theme.body(13, weight: .semibold))
        ps1Popup.translatesAutoresizingMaskIntoConstraints = false
        for q in GameSettings.PS1Quality.allCases { ps1Popup.addItem(withTitle: q.title) }
        ps1Popup.target = self
        ps1Popup.action = #selector(changed)
        ps1Info.lineBreakMode = .byWordWrapping
        ps1Info.maximumNumberOfLines = 0
        ps1Info.preferredMaxLayoutWidth = 560

        let audioHead = Theme.label("AUDIO", font: Theme.display(13), color: Theme.neonCyan)
        let volLabel = Theme.label("Volume:", font: Theme.body(13, weight: .semibold))
        volumeSlider.translatesAutoresizingMaskIntoConstraints = false
        volumeSlider.target = self
        volumeSlider.action = #selector(changed)
        volumeSlider.isContinuous = true

        let padHead = Theme.label("CONTROLLER", font: Theme.display(13), color: Theme.neonCyan)
        shortcutsCheck.target = self
        shortcutsCheck.action = #selector(changed)
        var legend = ControllerBridge.shortcuts.map { "SHARE + \($0.0.displayName.trimmingCharacters(in: .whitespaces)): \($0.2)" }
        legend.append("SHARE da solo: gettone (come sempre)")
        let legendLabel = Theme.label(legend.joined(separator: "\n"), font: Theme.body(12), color: Theme.textSecondary)
        legendLabel.maximumNumberOfLines = 0

        let keysHead = Theme.label("TASTIERA DURANTE IL GIOCO", font: Theme.display(13), color: Theme.neonCyan)
        let keys = Theme.label("Esc esci · P pausa · F2 salva stato · F4 carica stato · F8 screenshot · F10 audio · F11/F12 volume",
                               font: Theme.body(12), color: Theme.textSecondary)
        let note = Theme.label("Le impostazioni valgono dalla prossima partita.", font: Theme.body(11), color: Theme.textSecondary)

        let views: [NSView] = [title, videoHead, filterLabel, filterPopup, filterInfo, integerCheck, ps1Label, ps1Popup, ps1Info, audioHead, volLabel,
                               volumeSlider, volumeLabel, padHead, shortcutsCheck, legendLabel, keysHead, keys, note]
        for v in views { v.translatesAutoresizingMaskIntoConstraints = false; content.addSubview(v) }
        let L: CGFloat = 24
        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: content.topAnchor, constant: 18),
            title.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: L),
            videoHead.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 18),
            videoHead.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            filterLabel.topAnchor.constraint(equalTo: videoHead.bottomAnchor, constant: 12),
            filterLabel.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            filterPopup.centerYAnchor.constraint(equalTo: filterLabel.centerYAnchor),
            filterPopup.leadingAnchor.constraint(equalTo: filterLabel.trailingAnchor, constant: 10),
            filterPopup.widthAnchor.constraint(equalToConstant: 300),
            filterInfo.topAnchor.constraint(equalTo: filterPopup.bottomAnchor, constant: 6),
            filterInfo.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            filterInfo.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -L),
            integerCheck.topAnchor.constraint(equalTo: filterInfo.bottomAnchor, constant: 10),
            integerCheck.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            ps1Label.topAnchor.constraint(equalTo: integerCheck.bottomAnchor, constant: 16),
            ps1Label.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            ps1Popup.centerYAnchor.constraint(equalTo: ps1Label.centerYAnchor),
            ps1Popup.leadingAnchor.constraint(equalTo: ps1Label.trailingAnchor, constant: 10),
            ps1Popup.widthAnchor.constraint(equalToConstant: 380),
            ps1Info.topAnchor.constraint(equalTo: ps1Popup.bottomAnchor, constant: 6),
            ps1Info.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            ps1Info.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -L),
            audioHead.topAnchor.constraint(equalTo: ps1Info.bottomAnchor, constant: 20),
            audioHead.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            volLabel.topAnchor.constraint(equalTo: audioHead.bottomAnchor, constant: 12),
            volLabel.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            volumeSlider.centerYAnchor.constraint(equalTo: volLabel.centerYAnchor),
            volumeSlider.leadingAnchor.constraint(equalTo: volLabel.trailingAnchor, constant: 10),
            volumeSlider.widthAnchor.constraint(equalToConstant: 300),
            volumeLabel.centerYAnchor.constraint(equalTo: volLabel.centerYAnchor),
            volumeLabel.leadingAnchor.constraint(equalTo: volumeSlider.trailingAnchor, constant: 12),
            padHead.topAnchor.constraint(equalTo: volLabel.bottomAnchor, constant: 20),
            padHead.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            shortcutsCheck.topAnchor.constraint(equalTo: padHead.bottomAnchor, constant: 10),
            shortcutsCheck.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            legendLabel.topAnchor.constraint(equalTo: shortcutsCheck.bottomAnchor, constant: 6),
            legendLabel.leadingAnchor.constraint(equalTo: title.leadingAnchor, constant: 22),
            keysHead.topAnchor.constraint(equalTo: legendLabel.bottomAnchor, constant: 18),
            keysHead.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            keys.topAnchor.constraint(equalTo: keysHead.bottomAnchor, constant: 8),
            keys.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            note.topAnchor.constraint(equalTo: keys.bottomAnchor, constant: 14),
            note.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            note.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -16),
        ])
    }

    private func refresh() {
        filterPopup.selectItem(at: GameSettings.VideoFilter.allCases.firstIndex(of: GameSettings.videoFilter) ?? 0)
        integerCheck.state = GameSettings.integerScale ? .on : .off
        volumeSlider.integerValue = GameSettings.volume
        shortcutsCheck.state = GameSettings.padShortcuts ? .on : .off
        ps1Popup.selectItem(at: GameSettings.PS1Quality.allCases.firstIndex(of: GameSettings.ps1Quality) ?? 0)
        let bios = PS1Bios.found(in: RetroArchConfig.systemDirectory)
        ps1Info.stringValue = bios.isEmpty
            ? "Nessun BIOS PlayStation trovato: si usa la qualità originale. Per l'alta definizione metti il tuo BIOS originale "
              + "(es. scph5502.bin) in una cartella delle ROM e premi SCANSIONA ORA."
            : "BIOS trovato (\(bios.joined(separator: ", "))): l'alta definizione rende nitidi testi e poligoni 3D. "
              + "I filmati restano alla risoluzione originale del disco."
        updateVolumeLabel()
    }

    private func updateVolumeLabel() {
        let v = volumeSlider.integerValue
        volumeLabel.stringValue = v == 0 ? "MUTO" : "\(v)%"
    }

    @objc private func changed() {
        let f = GameSettings.VideoFilter.allCases[max(0, filterPopup.indexOfSelectedItem)]
        let changedFilter = f != GameSettings.videoFilter
        GameSettings.videoFilter = f
        GameSettings.integerScale = integerCheck.state == .on
        GameSettings.volume = volumeSlider.integerValue
        GameSettings.padShortcuts = shortcutsCheck.state == .on
        GameSettings.ps1Quality = GameSettings.PS1Quality.allCases[max(0, ps1Popup.indexOfSelectedItem)]
        updateVolumeLabel()
        if changedFilter {
            if f == .auto { GameSettings.clearFilterOverrides() }
            AppLog.write("Impostazioni: filtro video \(f.rawValue)")
        }
    }
}
