import AppKit

/// Indicatore in alto a destra: controller collegato o no.
final class ControllerStatusView: NSView {
    private let dot = NSView()
    private let label = Theme.label("", font: Theme.display(12))
    private let monitor: ControllerMonitor
    private var observer: NSObjectProtocol?

    init(monitor: ControllerMonitor) {
        self.monitor = monitor
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.borderWidth = 1.5
        dot.wantsLayer = true
        dot.layer?.cornerRadius = 5
        dot.translatesAutoresizingMaskIntoConstraints = false
        addSubview(dot); addSubview(label)
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 10), dot.heightAnchor.constraint(equalToConstant: 10),
            dot.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            dot.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: 34),
        ])
        observer = NotificationCenter.default.addObserver(forName: ControllerMonitor.didChange, object: monitor, queue: .main) {
            [weak self] _ in self?.update()
        }
        update()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non supportato") }

    deinit { if let o = observer { NotificationCenter.default.removeObserver(o) } }

    private func update() {
        let list = monitor.connected
        let color: NSColor
        if list.isEmpty {
            label.stringValue = "NESSUN CONTROLLER"
            color = Theme.textSecondary
        } else {
            let names = list.map { $0.name.uppercased() }
            label.stringValue = (names.count == 1 ? names[0] : "\(names.count) CONTROLLER") + " COLLEGATO"
            color = Theme.neonGreen
        }
        label.textColor = color
        toolTip = list.isEmpty ? "Collega il DualShock 4 via USB o abbinalo via Bluetooth (Share + PS)." :
            list.map { $0.name }.joined(separator: ", ")
        dot.layer?.backgroundColor = color.cgColor
        Theme.applyGlow(to: dot.layer, color: color, radius: list.isEmpty ? 0 : 6)
        layer?.borderColor = color.withAlphaComponent(0.6).cgColor
    }
}
