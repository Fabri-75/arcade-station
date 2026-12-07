import Foundation
import GameController

/// Ponte tra il DualShock 4 e RetroArch.
///
/// La versione di RetroArch che gira su Catalina (x86_64, 10.13+) non contiene il driver GameController
/// ("mfi"): ha solo il driver HID, che su alcuni Mac non vede il pad. ARCADE STATION legge quindi il
/// controller con GameController.framework (DualShock 4 via USB e Bluetooth da macOS 10.15) e invia lo
/// stato dei pulsanti al "gamepad di rete" di RetroArch (UDP 127.0.0.1:55400 + giocatore).
/// Gestisce anche la combinazione per uscire dal gioco.
final class ControllerBridge {
    static let basePort: UInt16 = 55400
    /// Richieste di salvataggio inviate durante la partita in corso (pad e pulsanti dell'app).
    static var saveRequests = 0

    /// Identificativi RetroPad (libretro.h, RETRO_DEVICE_ID_JOYPAD_*).
    enum Pad: Int {
        case b = 0, y, select, start, up, down, left, right, a, x, l, r, l2, r2, l3, r3
    }

    private let launcher: GameLauncher
    private var timer: Timer?
    private var lastState: [Int: UInt16] = [:]
    private var comboSince: Date?
    private var menuComboDown = false
    private var changesSent = 0
    private var firstInputLogged = false
    private var observer: NSObjectProtocol?
    private var mapping = ButtonMapping.standard
    private var shortcutStates: [Int: ShortcutState] = [:]
    private var pressedAt: [Int: [Int: Date]] = [:]
    private var previousForward: [Int: UInt16] = [:]
    private var buttonsSeen: UInt16 = 0
    private var psSeen = false
    private var touchDown: [Int: Bool] = [:]
    private var gcInputSeen = false
    private var hidEventsAtStart = 0

    /// Ogni pressione arriva al gioco per almeno 0,1 s: alcuni giochi arcade leggono START e gettone
    /// solo ogni pochi fotogrammi e perderebbero un tocco veloce.
    static let minimumPress: TimeInterval = 0.1

    private func holdAtLeast(_ state: UInt16, user: Int, at now: Date) -> UInt16 {
        var out = state
        var times = pressedAt[user] ?? [:]
        let before = lastState[user] ?? 0
        for bit in 0..<16 {
            let mask: UInt16 = 1 << UInt16(bit)
            if state & mask != 0 {
                if before & mask == 0 { times[bit] = now }
            } else if before & mask != 0, let t = times[bit], now.timeIntervalSince(t) < ControllerBridge.minimumPress {
                out |= mask   // rilasciato troppo presto: lo teniamo premuto ancora un attimo
            }
        }
        pressedAt[user] = times
        return out
    }

    /// SHARE come tasto modificatore: tenuto premuto, gli altri tasti diventano scorciatoie;
    /// premuto da solo vale come prima (gettone), inviato al rilascio.
    struct ShortcutState {
        var shareHeld = false
        var used = false            // usato per una scorciatoia: niente gettone
        var optionsDuring = false   // OPTIONS premuto mentre SHARE era giù
        var previous: UInt16 = 0
        var taps: [(bit: UInt16, from: Date, until: Date)] = []
    }

    static let shortcuts: [(PadButton, String, String)] = [
        (.r1, "SAVE_STATE", "salva lo stato"),
        (.l1, "LOAD_STATE", "carica l'ultimo stato"),
        (.square, "SCREENSHOT", "screenshot"),
        (.triangle, "PAUSE_TOGGLE", "pausa"),
        (.r2, "FILTER_NEXT", "filtro video successivo"),
        (.up, "VOLUME_UP", "volume +"),
        (.down, "VOLUME_DOWN", "volume −"),
        (.cross, "MUTE", "audio sì/no"),
    ]

    static func applyShortcuts(physical: UInt16, state st: inout ShortcutState, now: Date) -> (forward: UInt16, commands: [String]) {
        var forward = physical
        var commands: [String] = []
        if physical & PadButton.share.bit != 0 {
            if !st.shareHeld { st.shareHeld = true; st.used = false; st.optionsDuring = false }
            let pressed = physical & ~st.previous
            for (b, cmd, _) in shortcuts where pressed & b.bit != 0 {
                commands.append(cmd); st.used = true
            }
            if physical & PadButton.options.bit != 0 { st.optionsDuring = true }
            forward = 0
        } else if st.shareHeld {
            st.shareHeld = false
            // SHARE da solo = gettone; SHARE poi OPTIONS insieme (senza tenerli 1 s) = gettone + START.
            if !st.used {
                st.taps.append((PadButton.share.bit, now, now.addingTimeInterval(0.12)))
                if st.optionsDuring {
                    st.taps.append((PadButton.options.bit, now.addingTimeInterval(0.2), now.addingTimeInterval(0.35)))
                }
            }
        }
        st.taps.removeAll { now >= $0.until }
        for t in st.taps where now >= t.from { forward |= t.bit }
        st.previous = physical
        return (forward, commands)
    }

    init(launcher: GameLauncher) {
        self.launcher = launcher
    }

    func start() {
        HIDPadReader.shared.start()
        observer = NotificationCenter.default.addObserver(forName: GameLauncher.stateChanged, object: nil, queue: .main) { [weak self] _ in
            self?.launcherChanged()
        }
    }

    private func launcherChanged() {
        if launcher.isRunning, timer == nil {
            lastState = [:]; shortcutStates = [:]; pressedAt = [:]; previousForward = [:]; buttonsSeen = 0; psSeen = false; touchDown = [:]; gcInputSeen = false; hidEventsAtStart = HIDPadReader.shared.eventsReceived; comboSince = nil; menuComboDown = false; changesSent = 0; firstInputLogged = false
            assignPlayers()
            let resolved = ControllerProfiles.shared.resolve(for: launcher.running)
            mapping = resolved.mapping
            AppLog.write("Profilo tasti: \(resolved.scope.displayName)")
            let t = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in self?.poll() }
            RunLoop.main.add(t, forMode: .common)
            timer = t
            AppLog.write("Ponte controller attivo: \(GameLauncher.connectedControllers())")
        } else if !launcher.isRunning, let t = timer {
            t.invalidate(); timer = nil
            var seen = PadButton.allCases.filter { buttonsSeen & $0.bit != 0 }.map { $0.displayName.trimmingCharacters(in: .whitespaces) }
            if psSeen { seen.append("PS") }
            let hidEvents = HIDPadReader.shared.eventsReceived - hidEventsAtStart
            AppLog.write("Ponte controller fermo: \(changesSent) variazioni inviate a RetroArch · tasti premuti: \(seen.isEmpty ? "nessuno" : seen.joined(separator: ", ")) · salvataggi richiesti: \(ControllerBridge.saveRequests) · eventi IOKit HID: \(hidEvents) da \(HIDPadReader.shared.deviceNames.joined(separator: ", ").isEmpty ? "nessun pad" : HIDPadReader.shared.deviceNames.joined(separator: ", "))")
        }
    }

    /// Controller con profilo esteso (DualShock 4 e simili), nell'ordine di collegamento: giocatore 1, 2.
    private var pads: [GCController] {
        Array(GCController.controllers().filter { $0.extendedGamepad != nil }.prefix(2))
    }

    private func assignPlayers() {
        for (i, c) in pads.enumerated() {
            c.playerIndex = i == 0 ? .index1 : .index2
        }
    }

    // MARK: - Lettura

    /// Stato fisico del pad (bit di PadButton). La levetta sinistra vale come croce direzionale.
    static func physical(of gp: GCExtendedGamepad) -> UInt16 {
        var s: UInt16 = 0
        func set(_ b: PadButton, _ on: Bool) { if on { s |= b.bit } }
        let dead: Float = 0.5
        set(.up, gp.dpad.up.isPressed || gp.leftThumbstick.yAxis.value > dead)
        set(.down, gp.dpad.down.isPressed || gp.leftThumbstick.yAxis.value < -dead)
        set(.left, gp.dpad.left.isPressed || gp.leftThumbstick.xAxis.value < -dead)
        set(.right, gp.dpad.right.isPressed || gp.leftThumbstick.xAxis.value > dead)
        set(.cross, gp.buttonA.isPressed)
        set(.circle, gp.buttonB.isPressed)
        set(.square, gp.buttonX.isPressed)
        set(.triangle, gp.buttonY.isPressed)
        set(.l1, gp.leftShoulder.isPressed)
        set(.r1, gp.rightShoulder.isPressed)
        set(.l2, gp.leftTrigger.isPressed)
        set(.r2, gp.rightTrigger.isPressed)
        set(.l3, gp.leftThumbstickButton?.isPressed ?? false)
        set(.r3, gp.rightThumbstickButton?.isPressed ?? false)
        set(.share, gp.buttonOptions?.isPressed ?? false)
        set(.options, gp.buttonMenu.isPressed)
        return s
    }

    private func poll() {
        guard launcher.isRunning else { return }
        // Due fonti: GameController (solo se l'app è in primo piano) e IOKit HID (sempre, anche su Catalina
        // mentre RetroArch è in primo piano). Al gioco i tasti arrivano dal driver HID di RetroArch;
        // il ponte inoltra al gamepad di rete solo ciò che legge GameController.
        let gc = pads.compactMap { $0.extendedGamepad }.map { ControllerBridge.physical(of: $0) }
        let hid = HIDPadReader.shared.states
        let ps = HIDPadReader.shared.psPressed
        let touch = HIDPadReader.shared.touchPressed
        var comboHeld: Double?
        for user in 0..<min(2, max(gc.count, hid.count)) {
            let gcPhys = user < gc.count ? gc[user] : 0
            let phys = gcPhys | (user < hid.count ? hid[user] : 0)
            buttonsSeen |= phys
            if user < ps.count, ps[user] { psSeen = true }
            // Clic sul touchpad = pausa / riprendi.
            let t = user < touch.count && touch[user]
            if t && !(touchDown[user] ?? false) {
                AppLog.write("Controller: touchpad → PAUSE_TOGGLE")
                RetroArchCommand.send("PAUSE_TOGGLE")
            }
            touchDown[user] = t
            if gcPhys != 0 { gcInputSeen = true }
            var forward = phys
            if GameSettings.padShortcuts {
                var st = shortcutStates[user] ?? ShortcutState()
                let r = ControllerBridge.applyShortcuts(physical: phys, state: &st, now: Date())
                shortcutStates[user] = st
                forward = r.forward
                for c in r.commands {
                    AppLog.write("Controller: scorciatoia → \(c)")
                    if c == "FILTER_NEXT" { launcher.cycleFilter(); continue }
                    RetroArchCommand.send(c)
                    if c == "SAVE_STATE" { ControllerBridge.saveRequests += 1 }
                    if c.hasPrefix("VOLUME") { RetroArchCommand.send(c) }
                }
            }
            // I tasti con un comando (R3 = salva, L3 = carica…) li gestisce RetroArch stesso
            // (input_save_state_btn ecc. in retroarch.cfg): funzionano anche quando l'app non è in primo piano.
            let edges = phys & ~(previousForward[user] ?? 0)
            previousForward[user] = phys
            for b in PadButton.remappable where edges & b.bit != 0 {
                guard let cmd = mapping.command(for: b) else { continue }
                AppLog.write("Controller: \(b.displayName.trimmingCharacters(in: .whitespaces)) premuto → \(cmd.rawValue) (eseguito da RetroArch)")
                if cmd == .saveState { ControllerBridge.saveRequests += 1 }
            }
            if gcInputSeen {
                let now = holdAtLeast(mapping.retroState(physical: forward), user: user, at: Date())
                let before = lastState[user] ?? 0
                if now != before {
                    if !firstInputLogged && now != 0 {
                        firstInputLogged = true
                        AppLog.write("Ponte controller: primo pulsante ricevuto dal giocatore \(user + 1) durante il gioco")
                    }
                    for bit in 0..<16 {
                        let mask: UInt16 = 1 << UInt16(bit)
                        if (now & mask) != (before & mask) {
                            ControllerBridge.send(user: user, id: bit, pressed: now & mask != 0)
                            changesSent += 1
                        }
                    }
                    lastState[user] = now
                }
            }
            if user == 0 {
                comboHeld = ControllerBridge.quitComboHoldTime(physical: phys, combo: ControllerSettings.quitCombo)
            }
        }
        // Uscita dal gioco con la combinazione scelta (va tenuta premuta).
        if let hold = comboHeld {
            if comboSince == nil { comboSince = Date() }
            if Date().timeIntervalSince(comboSince!) >= hold {
                comboSince = nil
                AppLog.write("Controller: combinazione \(ControllerSettings.quitCombo.title) → uscita dal gioco")
                launcher.stop()
            }
        } else {
            comboSince = nil
        }
    }

    static func has(_ physical: UInt16, _ buttons: [PadButton]) -> Bool {
        buttons.allSatisfy { physical & $0.bit != 0 }
    }

    /// Tempo per cui tenere premuta la combinazione (tasti fisici, indipendenti dalla rimappatura),
    /// oppure nil se non è premuta.
    static func quitComboHoldTime(physical: UInt16, combo: ControllerSettings.QuitCombo) -> Double? {
        switch combo {
        case .optionsShare: return has(physical, [.options, .share]) ? 1.0 : nil
        case .l3r3: return has(physical, [.l3, .r3]) ? 0.5 : nil
        case .holdOptions: return physical == PadButton.options.bit ? 2.0 : nil
        case .none: return nil
        }
    }

    // MARK: - Invio a RetroArch

    /// Pacchetto del gamepad di rete di RetroArch: struct remote_message { int port, device, index, id; uint16_t state; }
    /// (20 byte con l'allineamento, little endian).
    static func packet(user: Int, id: Int, pressed: Bool) -> [UInt8] {
        var bytes: [UInt8] = []
        func int32(_ v: Int32) { withUnsafeBytes(of: v.littleEndian) { bytes.append(contentsOf: $0) } }
        int32(Int32(user))   // port
        int32(1)             // RETRO_DEVICE_JOYPAD
        int32(0)             // index
        int32(Int32(id))
        withUnsafeBytes(of: UInt16(pressed ? 1 : 0).littleEndian) { bytes.append(contentsOf: $0) }
        bytes.append(contentsOf: [0, 0])
        return bytes
    }

    static func send(user: Int, id: Int, pressed: Bool) {
        let fd = socket(AF_INET, SOCK_DGRAM, 0)
        guard fd >= 0 else { return }
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t((basePort + UInt16(user)).bigEndian)
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let data = packet(user: user, id: id, pressed: pressed)
        _ = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                sendto(fd, data, data.count, 0, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
    }
}
