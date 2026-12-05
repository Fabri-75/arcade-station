import AppKit

/// Stati salvati e screenshot di un gioco: riprendi da uno stato, elimina, apri gli screenshot.
final class SaveBrowserWindowController: NSWindowController {
    private var game: Game?
    private var onResume: ((Game, Int) -> Void)?
    private let stack = NSStackView()
    private let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    convenience init() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 620),
                         styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        w.title = "Salvataggi e screenshot"
        w.appearance = NSAppearance(named: .darkAqua)
        w.backgroundColor = Theme.background
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width: 560, height: 400)
        self.init(window: w)
        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        let doc = FlippedView()
        doc.translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        doc.addSubview(stack)
        scroll.documentView = doc
        w.contentView?.addSubview(scroll)
        guard let c = w.contentView else { return }
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: c.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: c.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: c.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: c.trailingAnchor),
            doc.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            stack.topAnchor.constraint(equalTo: doc.topAnchor, constant: 18),
            stack.leadingAnchor.constraint(equalTo: doc.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: doc.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: doc.bottomAnchor, constant: -18),
        ])
    }

    func show(for game: Game, onResume: @escaping (Game, Int) -> Void) {
        self.game = game
        self.onResume = onResume
        reload()
        window?.center()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    private func reload() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard let game = game else { return }
        stack.addArrangedSubview(Theme.label(game.title.uppercased(), font: Theme.display(18), color: Theme.neonPink))

        let states = SaveData.states(for: game)
        stack.addArrangedSubview(Theme.label("STATI SALVATI (\(states.count))", font: Theme.display(13), color: Theme.neonCyan))
        if states.isEmpty {
            stack.addArrangedSubview(hint("Nessuno stato salvato. Durante il gioco: SHARE + R1 sul controller oppure F2."))
        }
        for (i, s) in states.enumerated() { stack.addArrangedSubview(stateRow(s, latest: i == 0)) }

        let shots = SaveData.screenshots(for: game)
        stack.setCustomSpacing(22, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(Theme.label("SCREENSHOT (\(shots.count))", font: Theme.display(13), color: Theme.neonCyan))
        if shots.isEmpty {
            stack.addArrangedSubview(hint("Nessuno screenshot. Durante il gioco: SHARE + ▢ sul controller oppure F8."))
        } else {
            stack.addArrangedSubview(hint("Clic su un'immagine per aprirla in Anteprima."))
        }
        var row: NSStackView?
        for (i, shot) in shots.prefix(60).enumerated() {
            if i % 4 == 0 {
                row = NSStackView(); row!.spacing = 10
                stack.addArrangedSubview(row!)
            }
            row?.addArrangedSubview(imageButton(shot.url, size: NSSize(width: 136, height: 102), action: #selector(openShot(_:))))
        }
        if !shots.isEmpty {
            stack.addArrangedSubview(NeonButton(title: "MOSTRA NEL FINDER", color: Theme.neonYellow, fontSize: 12,
                                                target: self, action: #selector(revealShots)))
        }
    }

    private func hint(_ text: String) -> NSTextField {
        Theme.label(text, font: Theme.body(12), color: Theme.textSecondary)
    }

    private func stateRow(_ s: SaveData.State, latest: Bool) -> NSView {
        let thumb: NSView
        if let t = s.thumbnail {
            thumb = imageButton(t, size: NSSize(width: 120, height: 90), action: nil)
        } else {
            let box = NSView(); box.wantsLayer = true
            box.layer?.backgroundColor = Theme.panel.cgColor
            box.translatesAutoresizingMaskIntoConstraints = false
            box.widthAnchor.constraint(equalToConstant: 120).isActive = true
            box.heightAnchor.constraint(equalToConstant: 90).isActive = true
            thumb = box
        }
        let title = Theme.label(dateFormatter.string(from: s.date) + (latest ? "  · ultimo" : ""),
                                font: Theme.body(13, weight: .semibold))
        let sub = Theme.label("Slot \(s.slot)", font: Theme.body(11), color: Theme.textSecondary)
        let resume = NeonButton(title: "▶ RIPRENDI DA QUI", color: Theme.neonGreen, fontSize: 12, target: self, action: #selector(resume(_:)))
        resume.tag = s.slot
        let del = NeonButton(title: "ELIMINA", color: Theme.warning, fontSize: 11, target: self, action: #selector(deleteState(_:)))
        del.tag = s.slot
        for b in [resume, del] { b.heightAnchor.constraint(equalToConstant: 28).isActive = true }
        resume.widthAnchor.constraint(equalToConstant: 170).isActive = true
        del.widthAnchor.constraint(equalToConstant: 90).isActive = true
        let info = NSStackView(views: [title, sub, NSStackView(views: [resume, del])])
        info.orientation = .vertical
        info.alignment = .leading
        info.spacing = 6
        let row = NSStackView(views: [thumb, info])
        row.spacing = 14
        row.alignment = .top
        return row
    }

    private func imageButton(_ url: URL, size: NSSize, action: Selector?) -> NSButton {
        let b = NSButton(image: NSImage(contentsOf: url) ?? NSImage(), target: self, action: action)
        b.isBordered = false
        b.imageScaling = .scaleProportionallyUpOrDown
        b.toolTip = url.lastPathComponent
        b.identifier = NSUserInterfaceItemIdentifier(url.path)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.widthAnchor.constraint(equalToConstant: size.width).isActive = true
        b.heightAnchor.constraint(equalToConstant: size.height).isActive = true
        b.wantsLayer = true
        b.layer?.borderColor = Theme.panelBorder.cgColor
        b.layer?.borderWidth = 1
        return b
    }

    @objc private func resume(_ sender: NSButton) {
        guard let g = game else { return }
        window?.close()
        onResume?(g, sender.tag)
    }

    @objc private func deleteState(_ sender: NSButton) {
        guard let g = game, let s = SaveData.states(for: g).first(where: { $0.slot == sender.tag }) else { return }
        let a = NSAlert()
        a.messageText = "Eliminare questo stato salvato?"
        a.informativeText = "Il file viene spostato nel Cestino."
        a.addButton(withTitle: "Elimina")
        a.addButton(withTitle: "Annulla")
        guard let w = window else { return }
        a.beginSheetModal(for: w) { [weak self] r in
            if r == .alertFirstButtonReturn { SaveData.delete(s); self?.reload() }
        }
    }

    @objc private func openShot(_ sender: NSButton) {
        guard let p = sender.identifier?.rawValue else { return }
        NSWorkspace.shared.open(URL(fileURLWithPath: p))
    }

    @objc private func revealShots() {
        guard let g = game else { return }
        let urls = SaveData.screenshots(for: g).prefix(30).map { $0.url }
        NSWorkspace.shared.activateFileViewerSelecting(Array(urls))
    }
}

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}
