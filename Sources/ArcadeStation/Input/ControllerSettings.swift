import Foundation

/// Impostazioni del controller passate a RetroArch (salvate nelle preferenze dell'app).
enum ControllerSettings {
    /// Combinazioni per uscire dal gioco e tornare alla libreria (valori di input_quit_gamepad_combo).
    enum QuitCombo: Int, CaseIterable {
        case optionsShare = 4
        case l1r1OptionsShare = 3
        case l3r3 = 2
        case holdOptions = 7
        case none = 0
        var title: String {
            switch self {
            case .optionsShare: return "OPTIONS + SHARE (tieni premuto 1 s)"
            case .l1r1OptionsShare: return "L1 + R1 + OPTIONS + SHARE"
            case .l3r3: return "L3 + R3 (premi le due levette)"
            case .holdOptions: return "Tieni premuto OPTIONS (2 s)"
            case .none: return "Nessuna (solo tastiera: Esc)"
            }
        }
    }

    private static let quitKey = "controllerQuitCombo"

    static var quitCombo: QuitCombo {
        get {
            guard UserDefaults.standard.object(forKey: quitKey) != nil else { return .optionsShare }
            return QuitCombo(rawValue: UserDefaults.standard.integer(forKey: quitKey)) ?? .optionsShare
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: quitKey) }
    }

    /// Voci di retroarch.cfg relative al controller.
    /// Il pad è letto da ARCADE STATION (ControllerBridge) e inviato al gamepad di rete di RetroArch;
    /// resta attivo anche il driver HID di RetroArch (l'unico presente nella build per Catalina).
    static func retroArchEntries(quit: QuitCombo = quitCombo) -> [String: String] {
        [
            "input_joypad_driver": "hid",
            "network_remote_enable": "true",
            "network_remote_enable_user_p1": "true",
            "network_remote_enable_user_p2": "true",
            "network_remote_base_port": "\(ControllerBridge.basePort)",
            "input_autodetect_enable": "true",
            "input_max_users": "2",
            // L'uscita con il pad è gestita da ControllerBridge (combinazione tenuta premuta).
            "input_quit_gamepad_combo": "0",
            "input_menu_toggle_gamepad_combo": "0",
            "input_auto_game_focus": "0",
        ]
    }
}
