import Foundation
import GameController

/// Rileva collegamento/scollegamento dei controller (USB o Bluetooth).
/// Stato per l'interfaccia, via GameController.framework (macOS 10.15+: DualShock 4 USB e Bluetooth).
/// Durante il gioco il pad è letto con lo stesso framework e inoltrato a RetroArch (vedi ControllerBridge).
final class ControllerMonitor {
    static let didChange = Notification.Name("ControllerMonitorDidChange")

    struct Info: Equatable {
        let name: String
        let isDualShock4: Bool
    }

    private(set) var connected: [Info] = []
    private var observers: [NSObjectProtocol] = []

    func start() {
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] _ in
            self?.refresh()
        })
        observers.append(nc.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            self?.refresh()
        })
        refresh()
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    private func refresh() {
        let list = GCController.controllers().map { controller -> Info in
            let name = controller.vendorName ?? "Controller"
            let lower = name.lowercased()
            let ds4 = lower.contains("dualshock") || lower.contains("wireless controller")
            return Info(name: ds4 ? "DualShock 4" : name, isDualShock4: ds4)
        }
        guard list != connected else { return }
        connected = list
        NotificationCenter.default.post(name: ControllerMonitor.didChange, object: self)
    }
}
