import AppKit

/// Pulsante con bordo neon; usato per filtri (selezionabile) e azioni.
final class NeonButton: NSButton {
    var neonColor: NSColor { didSet { updateStyle() } }
    var isActive: Bool = false { didSet { updateStyle() } }
    private let fontSize: CGFloat
    private var hovering = false
    private var tracking: NSTrackingArea?

    init(title: String, color: NSColor, fontSize: CGFloat = 13, target: AnyObject?, action: Selector?) {
        self.neonColor = color
        self.fontSize = fontSize
        super.init(frame: .zero)
        self.title = title
        self.target = target
        self.action = action
        isBordered = false
        bezelStyle = .regularSquare
        setButtonType(.momentaryChange)
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.borderWidth = 1.5
        translatesAutoresizingMaskIntoConstraints = false
        focusRingType = .none
        updateStyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non supportato") }

    override var intrinsicContentSize: NSSize {
        let s = super.intrinsicContentSize
        return NSSize(width: s.width + 28, height: max(s.height + 14, fontSize + 18))
    }

    /// Cambia il testo mantenendo lo stile neon.
    func setNeonTitle(_ text: String) {
        title = text
        updateStyle()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    override func mouseEntered(with event: NSEvent) { hovering = true; updateStyle() }
    override func mouseExited(with event: NSEvent) { hovering = false; updateStyle() }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }

    private func updateStyle() {
        let lit = isActive || hovering
        let textColor = isActive ? Theme.background : (isEnabled ? neonColor : Theme.textSecondary)
        attributedTitle = NSAttributedString(string: title, attributes: [
            .font: Theme.display(fontSize),
            .foregroundColor: textColor,
        ])
        layer?.borderColor = (isEnabled ? neonColor : Theme.panelBorder).cgColor
        layer?.backgroundColor = isActive ? neonColor.cgColor : neonColor.withAlphaComponent(hovering ? 0.15 : 0.04).cgColor
        Theme.applyGlow(to: layer, color: neonColor, radius: lit ? 10 : 0, opacity: lit && isEnabled ? 0.8 : 0)
    }

    override var isEnabled: Bool { didSet { updateStyle() } }
}
