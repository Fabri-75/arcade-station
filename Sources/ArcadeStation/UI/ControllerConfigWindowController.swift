import AppKit
import GameController

/// Finestra "Configura tasti": profili predefinito / per emulatore / per gioco,
/// con prova dal vivo del pad (il tasto premuto si illumina).
final class ControllerConfigWindowController: NSWindowController {
    private var scopes: [ControllerProfiles.Scope] = []
    private var scope: ControllerProfiles.Scope = .standard
    private var mapping = ButtonMapping.standard
    private let profiles = ControllerProfiles.shared

    private let scopePopup = NSPopUpButton()
    private let scopeInfo = Theme.label("", font: Theme.body(12), color: Theme.textSecondary)
    private let liveLabel = Theme.label("Premi un tasto sul controller per vederlo qui.", font: Theme.body(12), color: Theme.neonCyan)
    private var rowLabels: [PadButton: NSTextField] = [:]
    private var rowPopups: [PadButton: NSPopUpButton] = [:]
    private var timer: Timer?
    private var lastPhysical: UInt16 = 0
    private var currentGame: Game?

    convenience init() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 610),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "Configura tasti del controller"
        w.appearance = NSAppearance(named: .darkAqua)
        w.backgroundColor = Theme.background
        w.isReleasedWhenClosed = false
        self.init(window: w)
        buildUI()
    }

    /// Mostra la finestra; se c'è un gioco selezionato, propone anche il profilo "solo questo gioco".
    func show(for game: Game?) {
        currentGame = game
        scopes = [.standard] + EmulatorKind.allCases.map { .emulator($0) }
        if let g = game { scopes.append(.game(id: g.id, title: g.title)) }
        scopePopup.removeAllItems()
        for s in scopes {
            scopePopup.addItem(withTitle: s.displayName + (profiles.has(s) ? "" : "  (usa il profilo generale)"))
        }
        // Aperta da un gioco: si modifica il profilo di quel gioco (creato alla prima modifica).
        select(game == nil ? 0 : scopes.count - 1)
        window?.center()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        startLive()
    }

    // MARK: - Interfaccia

    private func buildUI() {
        guard let content = window?.contentView else { return }
        let title = Theme.label("TASTI DEL CONTROLLER", font: Theme.display(18), color: Theme.neonPink)
        let scopeLabel = Theme.label("Profilo:", font: Theme.body(13, weight: .semibold))
        scopePopup.translatesAutoresizingMaskIntoConstraints = false
        scopePopup.target = self
        scopePopup.action = #selector(scopeChanged)

        let grid = NSGridView()
        grid.translatesAutoresizingMaskIntoConstraints = false
        grid.rowSpacing = 6
        grid.columnSpacing = 16
        for b in PadButton.remappable {
            let l = Theme.label(b.displayName, font: Theme.body(13, weight: .medium))
            let p = NSPopUpButton()
            p.translatesAutoresizingMaskIntoConstraints = false
            p.addItem(withTitle: "— nessuna funzione")
            p.lastItem?.tag = -1
            for f in ControllerBridge.Pad.assignable {
                p.addItem(withTitle: f.functionName)
                p.lastItem?.tag = f.rawValue
            }
            p.menu?.addItem(.separator())
            for c in PadCommand.allCases {
                p.addItem(withTitle: c.title)
                p.lastItem?.tag = c.code
            }
            p.target = self
            p.action = #selector(assignmentChanged(_:))
            p.identifier = NSUserInterfaceItemIdentifier("\(b)")
            p.widthAnchor.constraint(equalToConstant: 260).isActive = true
            rowLabels[b] = l
            rowPopups[b] = p
            grid.addRow(with: [l, p])
        }
        let fixed = Theme.label("Croce direzionale e levetta sinistra: movimento (fisse).", font: Theme.body(11), color: Theme.textSecondary)

        let standardBtn = NeonButton(title: "STANDARD", color: Theme.neonCyan, fontSize: 12, target: self, action: #selector(applyStandard))
        let fightBtn = NeonButton(title: "PICCHIADURO 6 TASTI", color: Theme.neonPink, fontSize: 12, target: self, action: #selector(applyFighting))
        let removeBtn = NeonButton(title: "USA PROFILO GENERALE", color: Theme.neonYellow, fontSize: 12, target: self, action: #selector(removeProfile))
        let presets = NSStackView(views: [standardBtn, fightBtn, removeBtn])
        presets.spacing = 10
        presets.translatesAutoresizingMaskIntoConstraints = false
        let fightInfo = Theme.label("Picchiaduro 6 tasti (FBNeo, es. Street Fighter II): ▢ △ R1 pugni, ✕ ◯ R2 calci.",
                                    font: Theme.body(11), color: Theme.textSecondary)
        let quitInfo = Theme.label("", font: Theme.body(11), color: Theme.textSecondary)
        quitInfo.stringValue = "Uscita dal gioco: \(ControllerSettings.quitCombo.title). Le modifiche si salvano subito."
        scopeInfo.lineBreakMode = .byWordWrapping
        scopeInfo.preferredMaxLayoutWidth = 500

        for v in [title, scopeLabel, scopePopup, scopeInfo, grid, fixed, presets, fightInfo, quitInfo, liveLabel] as [NSView] {
            content.addSubview(v)
        }
        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: content.topAnchor, constant: 18),
            title.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            scopeLabel.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 16),
            scopeLabel.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            scopePopup.centerYAnchor.constraint(equalTo: scopeLabel.centerYAnchor),
            scopePopup.leadingAnchor.constraint(equalTo: scopeLabel.trailingAnchor, constant: 10),
            scopePopup.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            scopeInfo.topAnchor.constraint(equalTo: scopePopup.bottomAnchor, constant: 6),
            scopeInfo.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            scopeInfo.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            grid.topAnchor.constraint(equalTo: scopeInfo.bottomAnchor, constant: 14),
            grid.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            fixed.topAnchor.constraint(equalTo: grid.bottomAnchor, constant: 8),
            fixed.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            presets.topAnchor.constraint(equalTo: fixed.bottomAnchor, constant: 14),
            presets.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            standardBtn.heightAnchor.constraint(equalToConstant: 30),
            fightBtn.heightAnchor.constraint(equalToConstant: 30),
            removeBtn.heightAnchor.constraint(equalToConstant: 30),
            fightInfo.topAnchor.constraint(equalTo: presets.bottomAnchor, constant: 8),
            fightInfo.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            quitInfo.topAnchor.constraint(equalTo: fightInfo.bottomAnchor, constant: 4),
            quitInfo.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            liveLabel.topAnchor.constraint(equalTo: quitInfo.bottomAnchor, constant: 12),
            liveLabel.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            liveLabel.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -16),
        ])
        for b in [standardBtn, fightBtn, removeBtn] { b.widthAnchor.constraint(greaterThanOrEqualToConstant: 120).isActive = true }
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
            self?.timer?.invalidate(); self?.timer = nil
        }
    }

    private func select(_ index: Int) {
        guard scopes.indices.contains(index) else { return }
        scopePopup.selectItem(at: index)
        scope = scopes[index]
        if let m = profiles.mapping(for: scope) {
            mapping = m
            scopeInfo.stringValue = "Profilo personalizzato: \(scope.displayName)."
        } else {
            // Nessun profilo proprio: si mostra quello che verrebbe usato, e lo si crea alla prima modifica.
            let inherited: (ButtonMapping, String)
            if case .game = scope, let g = currentGame {
                let r = profiles.resolve(for: g)
                inherited = (r.mapping, r.scope.displayName)
            } else {
                inherited = (profiles.mapping(for: .standard) ?? .standard, ControllerProfiles.Scope.standard.displayName)
            }
            mapping = inherited.0
            scopeInfo.stringValue = scope == .standard
                ? "Disposizione standard."
                : "Ora usa: \(inherited.1). Cambia un tasto per creare un profilo solo per questa voce."
        }
        refreshRows()
    }

    private func refreshRows() {
        for b in PadButton.remappable {
            rowPopups[b]?.selectItem(withTag: mapping.command(for: b)?.code ?? mapping.function(for: b)?.rawValue ?? -1)
        }
    }

    private func store() {
        profiles.set(mapping, for: scope)
        let idx = scopePopup.indexOfSelectedItem
        scopePopup.item(at: idx)?.title = scope.displayName
        scopeInfo.stringValue = "Profilo personalizzato: \(scope.displayName). Salvato."
        AppLog.write("Controller: profilo tasti salvato (\(scope.displayName))")
    }

    @objc private func scopeChanged() { select(scopePopup.indexOfSelectedItem) }

    @objc private func assignmentChanged(_ sender: NSPopUpButton) {
        guard let raw = sender.identifier?.rawValue,
              let b = PadButton.remappable.first(where: { "\($0)" == raw }) else { return }
        let tag = sender.selectedTag()
        if let cmd = PadCommand(code: tag) { mapping.assign(cmd, to: b) }
        else { mapping.assign(tag < 0 ? nil : ControllerBridge.Pad(rawValue: tag), to: b) }
        store()
    }

    @objc private func applyStandard() { mapping = .standard; refreshRows(); store() }
    @objc private func applyFighting() { mapping = .fighting6; refreshRows(); store() }

    @objc private func removeProfile() {
        profiles.remove(scope)
        scopePopup.item(at: scopePopup.indexOfSelectedItem)?.title =
            scope.displayName + (scope == .standard ? "" : "  (usa il profilo generale)")
        select(scopePopup.indexOfSelectedItem)
    }

    // MARK: - Prova dal vivo

    private func startLive() {
        timer?.invalidate()
        let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in self?.pollLive() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func pollLive() {
        guard let gp = GCController.controllers().first(where: { $0.extendedGamepad != nil })?.extendedGamepad else {
            liveLabel.stringValue = "Nessun controller collegato."
            return
        }
        let phys = ControllerBridge.physical(of: gp)
        guard phys != lastPhysical else { return }
        lastPhysical = phys
        for (b, l) in rowLabels { l.textColor = phys & b.bit != 0 ? Theme.neonGreen : Theme.textPrimary }
        let pressed = PadButton.allCases.filter { phys & $0.bit != 0 }
        if pressed.isEmpty {
            liveLabel.stringValue = "Premi un tasto sul controller per vederlo qui."
        } else {
            liveLabel.stringValue = pressed.map { b -> String in
                guard PadButton.remappable.contains(b) else { return b.displayName }
                return "\(b.displayName) → \(mapping.command(for: b)?.title ?? mapping.function(for: b)?.functionName ?? "nessuna funzione")"
            }.joined(separator: "   ·   ")
        }
    }
}
