import Foundation

/// Impostazioni del controller passate a RetroArch (salvate nelle preferenze dell'app).
enum ControllerSettings {
    /// Driver joypad di RetroArch.
    /// - mfi: GameController di Apple. Su Catalina (10.15) gestisce il DualShock 4 via USB e Bluetooth.
    /// - hid: lettura diretta IOKit con i profili autoconfig (alternativa).
    enum Driver: String, CaseIterable {
        case mfi, hid
        var title: String {
            switch self {
            case .mfi: return "Automatico – GameController (consigliato)"
            case .hid: return "Alternativo – HID"
            }
        }
    }

    /// Combinazioni per uscire dal gioco e tornare alla libreria (valori di input_quit_gamepad_combo).
    enum QuitCombo: Int, CaseIterable {
        case optionsShare = 4      // Start + Select
        case l1r1OptionsShare = 3  // L1 + R1 + Start + Select
        case l3r3 = 2
        case holdOptions = 7       // Start tenuto premuto
        case none = 0
        var title: String {
            switch self {
            case .optionsShare: return "OPTIONS + SHARE"
            case .l1r1OptionsShare: return "L1 + R1 + OPTIONS + SHARE"
            case .l3r3: return "L3 + R3 (premi le due levette)"
            case .holdOptions: return "Tieni premuto OPTIONS"
            case .none: return "Nessuna (solo tastiera: Esc)"
            }
        }
    }

    private static let driverKey = "controllerDriver"
    private static let quitKey = "controllerQuitCombo"

    static var driver: Driver {
        get { Driver(rawValue: UserDefaults.standard.string(forKey: driverKey) ?? "") ?? .mfi }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: driverKey) }
    }

    static var quitCombo: QuitCombo {
        get {
            guard UserDefaults.standard.object(forKey: quitKey) != nil else { return .optionsShare }
            return QuitCombo(rawValue: UserDefaults.standard.integer(forKey: quitKey)) ?? .optionsShare
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: quitKey) }
    }

    /// Voci di retroarch.cfg relative al controller.
    static func retroArchEntries(driver: Driver = driver, quit: QuitCombo = quitCombo) -> [String: String] {
        [
            "input_joypad_driver": driver.rawValue,
            "input_autodetect_enable": "true",
            "input_max_users": "2",
            "input_quit_gamepad_combo": "\(quit.rawValue)",
            // Menu di RetroArch dal pad: L3 + R3, solo se non già usato per uscire.
            "input_menu_toggle_gamepad_combo": quit == .l3r3 ? "0" : "2",
            "input_auto_game_focus": "0",
        ]
    }
}
