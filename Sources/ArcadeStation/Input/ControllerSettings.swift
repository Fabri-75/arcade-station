import Foundation

/// Impostazioni del controller passate a RetroArch (salvate nelle preferenze dell'app).
enum ControllerSettings {
    /// Combinazioni per uscire dal gioco e tornare alla libreria (valori di input_quit_gamepad_combo).
    enum QuitCombo: Int, CaseIterable {
        case optionsShare = 4
        case l3r3 = 2
        case holdOptions = 7
        case none = 0
        var title: String {
            switch self {
            case .optionsShare: return "OPTIONS + SHARE (tieni premuto 1 s)"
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

    /// Numero del tasto del DualShock 4 nel driver HID di RetroArch per macOS
    /// (profilo "Wireless Controller" di retroarch-joypad-autoconfig).
    static func hidButtonNumber(_ b: PadButton) -> Int {
        switch b {
        case .cross: return 0
        case .square: return 1
        case .share: return 2
        case .options: return 3
        case .up: return 4
        case .down: return 5
        case .left: return 6
        case .right: return 7
        case .circle: return 8
        case .triangle: return 9
        case .l1: return 10
        case .r1: return 11
        case .l2: return 12
        case .r2: return 13
        case .l3: return 14
        case .r3: return 15
        }
    }

    static func hotkeyKey(_ cmd: PadCommand) -> String {
        switch cmd {
        case .saveState: return "input_save_state_btn"
        case .loadState: return "input_load_state_btn"
        case .screenshot: return "input_screenshot_btn"
        case .pause: return "input_pause_toggle_btn"
        }
    }

    /// Tasti del pad con un comando (es. R3 = salva stato) come tasti rapidi di RetroArch: RetroArch legge
    /// il pad da sé anche quando ARCADE STATION non è in primo piano (su Catalina GameController no).
    static func hotkeyEntries(mapping: ButtonMapping) -> [String: String] {
        var e: [String: String] = ["input_enable_hotkey_btn": "nul"]
        for cmd in PadCommand.allCases { e[hotkeyKey(cmd)] = "nul" }
        for (b, cmd) in mapping.commands { e[hotkeyKey(cmd)] = "\(hidButtonNumber(b))" }
        return e
    }

    /// Levetta sinistra = croce direzionale (analog_dpad_mode 1), così i giochi arcade e 2D rispondono
    /// alla levetta come alle frecce. Il Nintendo 64 usa la levetta analogica vera.
    static func analogEntries(for platform: Platform) -> [String: String] {
        let mode = platform == .n64 ? "0" : "1"
        return ["input_player1_analog_dpad_mode": mode, "input_player2_analog_dpad_mode": mode]
    }
}
