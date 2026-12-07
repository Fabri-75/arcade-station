import AppKit

/// Diagnostica da copiare e incollare all'assistenza: versione, registri filtrati, configurazione, file salvati.
enum Diagnostics {
    static func report() -> String {
        var out: [String] = []
        let info = Bundle.main.infoDictionary
        out.append("ARCADE STATION \(info?["CFBundleShortVersionString"] ?? "?") (\(info?["CFBundleVersion"] ?? "?"))")
        out.append("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        out.append("Controller: \(GameLauncher.connectedControllers())")
        let hid = HIDPadReader.shared
        out.append("Pad letti con IOKit HID: \(hid.deviceNames.isEmpty ? "nessuno" : hid.deviceNames.joined(separator: ", ")) · eventi ricevuti: \(hid.eventsReceived)")
        out.append("Impostazioni: scorciatoie=\(GameSettings.padShortcuts) filtro=\(GameSettings.videoFilter.rawValue) uscita=\(ControllerSettings.quitCombo.rawValue)")
        out.append("Porte UDP: comandi 55355 \(portState(55355)) · pad 55400 \(portState(55400))")

        out.append("\n--- registro app (ultime righe utili) ---")
        if let t = try? String(contentsOf: AppLog.fileURL, encoding: .utf8) {
            let keys = ["Avvio", "Fine", "Controller", "Ponte", "Profilo", "Salvataggi", "scorciatoia", "Porta", "Emulatore", "Riprendi", "Chiusura", "IOKit", "controller"]
            out += t.split(separator: "\n").filter { l in keys.contains { l.contains($0) } }.suffix(40).map { String($0.prefix(400)) }
        }
        out.append("\n--- registro RetroArch (ultima partita) ---")
        if let t = try? String(contentsOf: RetroArchConfig.lastLogFile, encoding: .utf8) {
            let keys = ["[NetCMD]", "[State]", "[Network]", "ERROR", "[Content]", "[Core]", "save", "Save", "bind", "Command", "[Input]", "[Autoconf]", "[IOHID]", "[Joypad]"]
            var seen = Set<String>()
            for l in t.split(separator: "\n") where keys.contains(where: { l.contains($0) }) {
                let s = String(l.prefix(300))
                if seen.insert(s).inserted { out.append(s) }
                if seen.count >= 45 { break }
            }
        } else {
            out.append("(nessun registro)")
        }
        out.append("\n--- retroarch.cfg ---")
        if let t = try? String(contentsOf: RetroArchConfig.configFile, encoding: .utf8) {
            let keys = ["network_cmd", "network_remote_enable ", "network_remote_base", "savestate", "state_slot", "input_save_state",
                        "input_load_state", "savestate_directory", "sort_savestates", "input_joypad_driver", "input_enable_hotkey", "input_screenshot_btn", "input_pause_toggle_btn", "input_quit_gamepad"]
            out += t.split(separator: "\n").filter { l in keys.contains { l.hasPrefix($0) } }.map(String.init)
        }
        out.append("\n--- cartella Stati ---")
        let fm = FileManager.default
        if let e = fm.enumerator(at: RetroArchConfig.statesDirectory, includingPropertiesForKeys: nil) {
            let files = e.compactMap { ($0 as? URL)?.path.replacingOccurrences(of: RetroArchConfig.statesDirectory.path, with: "") }
            out.append(files.isEmpty ? "(vuota)" : files.prefix(30).joined(separator: "\n"))
        }
        out.append("\n--- processi RetroArch in esecuzione ---")
        out.append(runningRetroArch().isEmpty ? "nessuno" : runningRetroArch())
        return out.joined(separator: "\n")
    }

    static func copyToPasteboard() {
        let text = report()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        let a = NSAlert()
        a.messageText = "Diagnostica copiata"
        a.informativeText = "Ora incollala (⌘V) nella chat con l'assistente. Contiene solo dati di ARCADE STATION: "
            + "versioni, registri delle partite, impostazioni e nomi dei file salvati."
        a.runModal()
    }

    /// "libera" se si può aprire, altrimenti "occupata" (es. da RetroArch in gioco o da un altro programma).
    static func portState(_ port: UInt16) -> String {
        udpPortFree(port) ? "libera" : "occupata"
    }

    static func udpPortFree(_ port: UInt16) -> Bool {
        let fd = socket(AF_INET, SOCK_DGRAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t(port.bigEndian)
        addr.sin_addr.s_addr = INADDR_ANY
        let r = withUnsafePointer(to: &addr) { p in
            p.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        return r == 0
    }

    static func runningRetroArch() -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/ps")
        p.arguments = ["-axo", "pid,etime,command"]
        let pipe = Pipe()
        p.standardOutput = pipe
        do { try p.run() } catch { return "?" }
        p.waitUntilExit()
        let text = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return text.split(separator: "\n").filter { $0.contains("RetroArch") && !$0.contains("/bin/ps") }
            .map { String($0.prefix(200)) }.joined(separator: "\n")
    }
}
