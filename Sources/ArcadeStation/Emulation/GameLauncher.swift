import GameController
import AppKit

/// Avvia un gioco in RetroArch con il core giusto, segue il processo e riporta l'utente alla libreria.
final class GameLauncher {
    static let stateChanged = Notification.Name("GameLauncherStateChanged")

    struct Outcome {
        let game: Game
        let exitCode: Int32
        let duration: TimeInterval
        let error: String?       // messaggio per l'utente se l'avvio è fallito
        var notice: String? = nil // avviso non bloccante (es. salvataggi non supportati)
    }

    private(set) var running: Game?
    private var process: Process?
    private var startDate = Date()
    /// Filtro video della partita in corso (cambia con SHARE + R2).
    private(set) var currentFilter: GameSettings.VideoFilter = .none

    /// Passa al filtro successivo mentre si gioca e lo ricorda per questo sistema.
    func cycleFilter() {
        guard let g = running else { return }
        let next = GameSettings.nextFilter(after: currentFilter)
        currentFilter = next
        if GameSettings.videoFilter == .auto {
            GameSettings.setFilterOverride(next, for: g.system)
        } else {
            GameSettings.videoFilter = next
        }
        let shaders = EmulatorInstaller.assetsDirectory.appendingPathComponent("shaders", isDirectory: true)
        AppLog.write("Filtro video cambiato durante il gioco: \(next.title)")
        RetroArchCommand.send("SET_SHADER " + GameSettings.runtimePresetPath(next, shaderDirectory: shaders))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            RetroArchCommand.send("SHOW_MSG Filtro: \(next.title) (SHARE + R2 per cambiare)")
        }
    }

    var isRunning: Bool { running != nil }

    /// Avvia il gioco. `extraArguments` serve ai test automatici.
    func launch(_ game: Game, extraArguments: [String] = [], completion: @escaping (Outcome) -> Void) {
        guard running == nil else { return }
        guard let romPath = game.romPath, FileManager.default.fileExists(atPath: romPath) else {
            completion(Outcome(game: game, exitCode: -1, duration: 0, error: "Il file del gioco non si trova più: \(game.romPath ?? "?")"))
            return
        }
        running = game
        ControllerBridge.saveRequests = 0
        notify()
        // PlayStation in alta definizione con SwanStation se c'è un BIOS originale, altrimenti PCSX ReARMed.
        var emulator = game.emulator
        if game.system == .ps1, GameSettings.ps1Quality != .original {
            if PS1Bios.prepareForSwanStation(system: RetroArchConfig.systemDirectory) {
                emulator = .swanstation
            } else {
                AppLog.write("PlayStation: nessun BIOS originale, uso PCSX ReARMed (qualità originale)")
            }
        }
        let filter = GameSettings.effectiveFilter(for: game.system)
        currentFilter = filter
        AppLog.write("Filtro video: \(filter.title)\(GameSettings.videoFilter == .auto ? " (automatico)" : "")")
        var hotkeys = ControllerSettings.hotkeyEntries(mapping: ControllerProfiles.shared.resolve(for: game).mapping)
        for (k, v) in ControllerSettings.analogEntries(for: game.system) { hotkeys[k] = v }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            do {
                try EmulatorInstaller.ensureInstalled()
                try RetroArchConfig.write(settings: hotkeys)
            } catch {
                DispatchQueue.main.async { self.finish(game, code: -1, error: error.localizedDescription, completion: completion) }
                return
            }
            self.freeCommandPorts()
            let core = EmulatorInstaller.coreURL(for: emulator)
            guard FileManager.default.fileExists(atPath: core.path) else {
                DispatchQueue.main.async {
                    self.finish(game, code: -1, error: "Manca il core \(core.lastPathComponent) per \(game.emulator.displayName).", completion: completion)
                }
                return
            }
            let p = Process()
            p.executableURL = EmulatorInstaller.retroArchBinary
            let shaderDir = EmulatorInstaller.assetsDirectory.appendingPathComponent("shaders")
            p.arguments = ["--verbose", "-L", core.path, "--config", RetroArchConfig.configFile.path]
                + GameSettings.launchArguments(shaderDirectory: shaderDir, filter: filter)
                + extraArguments + [romPath]
            FileManager.default.createFile(atPath: RetroArchConfig.lastLogFile.path, contents: nil)
            if let log = try? FileHandle(forWritingTo: RetroArchConfig.lastLogFile) {
                p.standardOutput = log
                p.standardError = log
            }
            p.terminationHandler = { proc in
                DispatchQueue.main.async {
                    let quick = Date().timeIntervalSince(self.startDate) < 4
                    var err: String?
                    if proc.terminationStatus != 0 || (quick && extraArguments.isEmpty && self.logShowsFailure()) {
                        err = "L'emulatore si è chiuso subito (codice \(proc.terminationStatus)).\n\n" + self.logTail()
                    }
                    // N64: se il core si chiude subito con la resa grafica su scheda video (GLideN64),
                    // si riprova da solo con la resa software (Angrylion) e la scelta resta salvata.
                    // PlayStation HD: se SwanStation non parte, si torna da soli a PCSX ReARMed (qualità originale).
                    if emulator == .swanstation, quick, proc.terminationStatus != 0 || self.logShowsFailure() {
                        AppLog.write("PlayStation: SwanStation non è partito (codice \(proc.terminationStatus)), torno a PCSX ReARMed")
                        GameSettings.ps1Quality = .original
                        self.running = nil
                        self.process = nil
                        self.launch(game, extraArguments: extraArguments, completion: completion)
                        return
                    }
                    if game.system == .n64, quick, proc.terminationStatus != 0, GameSettings.n64Renderer == .gpu {
                        AppLog.write("N64: GLideN64 si è chiuso (codice \(proc.terminationStatus)), riprovo con la resa software Angrylion")
                        GameSettings.n64Renderer = .software
                        self.running = nil
                        self.process = nil
                        self.launch(game, extraArguments: extraArguments, completion: completion)
                        return
                    }
                    self.finish(game, code: proc.terminationStatus, error: err, completion: completion)
                }
            }
            AppLog.write("Controller collegati (GameController): \(GameLauncher.connectedControllers())")
            AppLog.write("Avvio \(game.title) [\(game.setName ?? game.id)] con \(core.lastPathComponent)")
            do {
                self.startDate = Date()
                try p.run()
                DispatchQueue.main.async { self.process = p }
            } catch {
                DispatchQueue.main.async {
                    self.finish(game, code: -1, error: "Impossibile avviare RetroArch: \(error.localizedDescription)", completion: completion)
                }
            }
        }
    }

    /// Chiude il gioco in corso (comando QUIT a RetroArch, poi terminazione forzata se serve).
    func stop() {
        guard let p = process, p.isRunning else { return }
        AppLog.write("Chiusura gioco: comando QUIT a RetroArch")
        RetroArchCommand.send("QUIT")
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if p.isRunning { AppLog.write("Chiusura gioco: RetroArch non ha risposto, terminazione forzata"); p.terminate() }
        }
    }

    private func finish(_ game: Game, code: Int32, error: String?, completion: (Outcome) -> Void) {
        let duration = Date().timeIntervalSince(startDate)
        logControllerLines()
        let notice = saveStateReport(game)
        AppLog.write("Fine \(game.title): codice \(code), \(Int(duration)) s\(error != nil ? ", errore" : "")")
        running = nil
        process = nil
        notify()
        completion(Outcome(game: game, exitCode: code, duration: duration, error: error, notice: notice))
    }

    /// Esito dei salvataggi di stato nella partita (dal registro di RetroArch) e avviso se il core li rifiuta.
    private func saveStateReport(_ game: Game) -> String? {
        guard let text = try? String(contentsOf: RetroArchConfig.lastLogFile, encoding: .utf8) else { return nil }
        let keys = ["[State]", "[NetCMD]", "save state", "Saved state", "Failed to save", "Failed to load", "Loaded state", "savestate"]
        let lines = text.split(separator: "\n").filter { l in keys.contains { l.localizedCaseInsensitiveContains($0) } }
        let fresh = SaveData.states(for: game).filter { $0.date >= startDate }
        AppLog.write("Salvataggi di stato in questa partita: \(fresh.count) nuovi" +
                     (lines.isEmpty ? " · nessuna riga [State] nel registro di RetroArch" : " · " + lines.suffix(8).joined(separator: " | ")))
        let requests = ControllerBridge.saveRequests
        let received = text.components(separatedBy: "Saving state").count - 1
        let rejected = text.contains("does not support save states") || text.contains("Failed to save")
        if (requests > 0 || received > 0 || rejected) && fresh.isEmpty {
            let detail = lines.suffix(4).map { String($0).replacingOccurrences(of: "[INFO] ", with: "") }.joined(separator: "\n")
            return "Richieste di salvataggio: \(requests) dal controller o dall'app, \(received / 2 > 0 ? received / 2 : received) ricevute da RetroArch.\n"
                + "Stati creati: nessuno.\n\nEmulatore: \(game.emulator.displayName) · gioco: \(game.setName ?? game.title)\n\n"
                + (detail.isEmpty ? "RetroArch non ha registrato nessun salvataggio: il comando non è arrivato." : "Risposta di RetroArch:\n" + detail)
                + (text.contains("[NetCMD]") && text.contains("Failed to bind") ? "\n\n⚠ Il canale dei comandi (porta 55355) era occupato." : "")
                + "\n\nMenu Aiuto → Copia diagnostica per l'assistenza, poi incollala nella chat."
                + (game.emulator == .mame && game.emulatorOptions?["fbneo"] != nil
                    ? "\n\nCon MAME 2003-Plus alcuni giochi non si possono salvare. Nella scheda del gioco scegli Emulatore → FinalBurn Neo e riprova."
                    : "\n\nMandami una foto di questo messaggio.")
        }
        if text.contains("does not support save states") {
            return "\(game.emulator.displayName) non supporta i salvataggi di stato per \(game.title). "
                + (game.emulatorOptions?["fbneo"] != nil && game.emulator != .fbneo
                   ? "Nella scheda del gioco scegli Emulatore → FinalBurn Neo, che li supporta."
                   : "Puoi comunque giocare normalmente.")
        }
        if text.contains("Failed to save state") {
            return "RetroArch non è riuscito a salvare lo stato di \(game.title). Dettagli in Aiuto → Mostra registro."
        }
        return nil
    }

    /// Le porte dei comandi (55355) e del pad (55400/1) devono essere libere prima di avviare RetroArch:
    /// se un RetroArch rimasto aperto le occupa, salvataggi, pausa e pad non gli arriverebbero.
    private func freeCommandPorts() {
        let ports: [UInt16] = [UInt16(RetroArchConfig.commandPort), ControllerBridge.basePort, ControllerBridge.basePort + 1]
        let busy = ports.filter { !Diagnostics.udpPortFree($0) }
        guard !busy.isEmpty else { AppLog.write("Porte comandi e pad libere"); return }
        AppLog.write("Porta occupata prima dell'avvio: \(busy) · processi: \(Diagnostics.runningRetroArch().replacingOccurrences(of: "\n", with: " | "))")
        let kill = Process()
        kill.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        kill.arguments = ["-f", EmulatorInstaller.retroArchBinary.path]
        try? kill.run()
        kill.waitUntilExit()
        Thread.sleep(forTimeInterval: 1.0)
        let still = ports.filter { !Diagnostics.udpPortFree($0) }
        AppLog.write(still.isEmpty ? "Porta liberata (chiuso un RetroArch rimasto aperto)"
                                   : "Porta ancora occupata: \(still) (un altro programma la usa)")
    }

    static func connectedControllers() -> String {
        let names = GCController.controllers().map { c -> String in
            "\(c.vendorName ?? "?")\(c.extendedGamepad != nil ? " (extended)" : "")"
        }
        return names.isEmpty ? "nessuno" : names.joined(separator: ", ")
    }

    private func notify() { NotificationCenter.default.post(name: GameLauncher.stateChanged, object: self) }

    /// Copia nel registro di ARCADE STATION le righe di RetroArch sui controller (per la diagnosi).
    private func logControllerLines() {
        guard let text = try? String(contentsOf: RetroArchConfig.lastLogFile, encoding: .utf8) else { return }
        let keys = ["[Autoconf]", "[HID]", "joypad", "Joypad", "remote interface", "Controller", "controller"]
        let lines = text.split(separator: "\n").filter { l in keys.contains { l.contains($0) } }
        AppLog.write("Controller visti da RetroArch (driver hid): " +
                     (lines.isEmpty ? "nessuno" : lines.suffix(12).joined(separator: " | ")))
    }

    private func logTail(lines: Int = 12) -> String {
        guard let text = try? String(contentsOf: RetroArchConfig.lastLogFile, encoding: .utf8) else { return "" }
        let interesting = text.split(separator: "\n").filter { $0.contains("[ERROR]") || $0.contains("[WARN]") || $0.localizedCaseInsensitiveContains("fail") }
        return (interesting.isEmpty ? Array(text.split(separator: "\n").suffix(lines)) : Array(interesting.suffix(lines))).joined(separator: "\n")
    }

    private func logShowsFailure() -> Bool {
        guard let text = try? String(contentsOf: RetroArchConfig.lastLogFile, encoding: .utf8) else { return false }
        return text.contains("Failed to load content") || text.contains("[ERROR] [Content]")
    }
}

/// Comandi di rete di RetroArch (UDP su localhost): QUIT, PAUSE_TOGGLE, SAVE_STATE, LOAD_STATE, SCREENSHOT, MENU_TOGGLE…
enum RetroArchCommand {
    static func send(_ command: String) {
        let fd = socket(AF_INET, SOCK_DGRAM, 0)
        guard fd >= 0 else { return }
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t(UInt16(RetroArchConfig.commandPort).bigEndian)
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let data = Array(command.utf8)
        _ = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                sendto(fd, data, data.count, 0, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
    }
}
