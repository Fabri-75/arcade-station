import Foundation

/// Tasti fisici del DualShock 4 (bit dello stato letto da GameController).
enum PadButton: Int, CaseIterable, Codable {
    case up = 0, down, left, right
    case cross, circle, square, triangle, l1, r1, l2, r2, l3, r3, share, options

    /// Tasti che si possono rimappare (le direzioni restano fisse).
    static let remappable: [PadButton] = [.cross, .circle, .square, .triangle, .l1, .r1, .l2, .r2, .l3, .r3, .share, .options]

    var displayName: String {
        switch self {
        case .up: return "Su"
        case .down: return "Giù"
        case .left: return "Sinistra"
        case .right: return "Destra"
        case .cross: return "✕  Croce"
        case .circle: return "◯  Cerchio"
        case .square: return "▢  Quadrato"
        case .triangle: return "△  Triangolo"
        case .l1: return "L1"
        case .r1: return "R1"
        case .l2: return "L2"
        case .r2: return "R2"
        case .l3: return "L3 (levetta sinistra)"
        case .r3: return "R3 (levetta destra)"
        case .share: return "SHARE"
        case .options: return "OPTIONS"
        }
    }

    var bit: UInt16 { 1 << UInt16(rawValue) }
}

/// Funzioni RetroPad assegnabili a un tasto.
extension ControllerBridge.Pad {
    static let assignable: [ControllerBridge.Pad] = [.b, .a, .y, .x, .l, .r, .l2, .r2, .l3, .r3, .select, .start]

    var functionName: String {
        switch self {
        case .b: return "B · tasto 1 (fuoco C64)"
        case .a: return "A · tasto 2"
        case .y: return "Y · tasto 3"
        case .x: return "X · tasto 4"
        case .l: return "L · tasto 5"
        case .r: return "R · tasto 6"
        case .l2: return "L2"
        case .r2: return "R2"
        case .l3: return "L3"
        case .r3: return "R3"
        case .select: return "SELECT · gettone"
        case .start: return "START"
        case .up: return "Su"
        case .down: return "Giù"
        case .left: return "Sinistra"
        case .right: return "Destra"
        }
    }
}

/// Azioni di RetroArch assegnabili a un tasto (comandi di rete). Codice salvato = 100 + indice.
enum PadCommand: String, CaseIterable {
    case saveState = "SAVE_STATE", loadState = "LOAD_STATE", screenshot = "SCREENSHOT", pause = "PAUSE_TOGGLE"

    var code: Int { 100 + PadCommand.allCases.firstIndex(of: self)! }
    init?(code: Int) {
        let i = code - 100
        guard PadCommand.allCases.indices.contains(i) else { return nil }
        self = PadCommand.allCases[i]
    }

    var title: String {
        switch self {
        case .saveState: return "💾 Salva stato"
        case .loadState: return "↺ Carica l'ultimo stato"
        case .screenshot: return "📷 Screenshot"
        case .pause: return "⏸ Pausa"
        }
    }
}

/// Assegnazione tasto fisico → funzione RetroPad (nil = nessuna funzione) oppure comando.
struct ButtonMapping: Equatable {
    var assignments: [PadButton: ControllerBridge.Pad?]
    var commands: [PadButton: PadCommand] = [:]

    static let standard = ButtonMapping(assignments: [
        .cross: .b, .circle: .a, .square: .y, .triangle: .x,
        .l1: .l, .r1: .r, .l2: .l2, .r2: .r2, .l3: ControllerBridge.Pad?.none, .r3: ControllerBridge.Pad?.none,
        .share: .select, .options: .start,
    ], commands: [.r3: .saveState, .l3: .loadState])

    /// Picchiaduro a 6 tasti con FBNeo (Street Fighter II e simili): pugni Y, X, L e calci B, A, R.
    /// Sul pad: Quadrato/Triangolo/R1 = pugni, Croce/Cerchio/R2 = calci.
    static let fighting6 = ButtonMapping(assignments: [
        .square: .y, .triangle: .x, .r1: .l,
        .cross: .b, .circle: .a, .r2: .r,
        .l1: .l, .l2: .r, .l3: ControllerBridge.Pad?.none, .r3: ControllerBridge.Pad?.none,
        .share: .select, .options: .start,
    ], commands: [.r3: .saveState, .l3: .loadState])

    func command(for button: PadButton) -> PadCommand? {
        if assignments[button] != nil { return commands[button] }
        return ButtonMapping.standard.commands[button]
    }

    func function(for button: PadButton) -> ControllerBridge.Pad? {
        if command(for: button) != nil { return nil }
        if let f = assignments[button] { return f }
        return ButtonMapping.standard.assignments[button] ?? nil
    }

    /// Converte lo stato fisico del pad nello stato RetroPad da inviare a RetroArch.
    func retroState(physical: UInt16) -> UInt16 {
        var s: UInt16 = 0
        let dirs: [(PadButton, ControllerBridge.Pad)] = [(.up, .up), (.down, .down), (.left, .left), (.right, .right)]
        for (b, p) in dirs where physical & b.bit != 0 { s |= 1 << UInt16(p.rawValue) }
        for b in PadButton.remappable where physical & b.bit != 0 {
            if let p = function(for: b) { s |= 1 << UInt16(p.rawValue) }
        }
        return s
    }

    // Forma salvata su disco: nome tasto → id RetroPad (-1 = nessuna funzione).
    var stored: [String: Int] {
        var d: [String: Int] = [:]
        for b in PadButton.remappable { d["\(b)"] = command(for: b)?.code ?? function(for: b)?.rawValue ?? -1 }
        return d
    }

    init(assignments: [PadButton: ControllerBridge.Pad?], commands: [PadButton: PadCommand] = [:]) {
        self.assignments = assignments
        self.commands = commands
    }

    init(stored: [String: Int]) {
        var a: [PadButton: ControllerBridge.Pad?] = [:]
        var c: [PadButton: PadCommand] = [:]
        for b in PadButton.remappable {
            guard let v = stored["\(b)"] else { continue }
            if let cmd = PadCommand(code: v) { c[b] = cmd; a[b] = .some(nil) }
            else { a[b] = v < 0 ? .some(nil) : ControllerBridge.Pad(rawValue: v) }
        }
        assignments = a
        commands = c
    }

    /// Assegna una funzione RetroPad (o nessuna) togliendo un eventuale comando.
    mutating func assign(_ pad: ControllerBridge.Pad?, to b: PadButton) {
        assignments[b] = .some(pad)
        commands[b] = nil
    }

    mutating func assign(_ cmd: PadCommand, to b: PadButton) {
        assignments[b] = .some(nil)
        commands[b] = cmd
    }
}

/// Profili dei tasti: predefinito, per emulatore, per gioco. Vince il più specifico.
final class ControllerProfiles {
    static let shared = ControllerProfiles(file: AppPaths.supportDirectory.appendingPathComponent("controller-profiles.json"))
    static let didChange = Notification.Name("ControllerProfilesDidChange")

    enum Scope: Equatable {
        case standard
        case emulator(EmulatorKind)
        case game(id: String, title: String)

        var key: String {
            switch self {
            case .standard: return "default"
            case .emulator(let e): return "emulator:\(e.rawValue)"
            case .game(let id, _): return "game:\(id)"
            }
        }

        var displayName: String {
            switch self {
            case .standard: return "Predefinito (tutti i giochi)"
            case .emulator(let e): return "Tutti i giochi \(e.displayName)"
            case .game(_, let title): return "Solo \(title)"
            }
        }
    }

    private let file: URL
    private var profiles: [String: [String: Int]]

    init(file: URL) {
        self.file = file
        profiles = JSONStorage.load([String: [String: Int]].self, from: file) ?? [:]
    }

    func has(_ scope: Scope) -> Bool { scope == .standard || profiles[scope.key] != nil }

    func mapping(for scope: Scope) -> ButtonMapping? {
        profiles[scope.key].map(ButtonMapping.init(stored:))
    }

    func set(_ mapping: ButtonMapping, for scope: Scope) {
        profiles[scope.key] = mapping.stored
        save()
    }

    func remove(_ scope: Scope) {
        profiles[scope.key] = nil
        save()
    }

    /// Profilo da usare per un gioco: quello del gioco, poi quello dell'emulatore, poi il predefinito.
    func resolve(for game: Game?) -> (mapping: ButtonMapping, scope: Scope) {
        if let g = game {
            let gs = Scope.game(id: g.id, title: g.title)
            if let m = mapping(for: gs) { return (m, gs) }
            let es = Scope.emulator(g.emulator)
            if let m = mapping(for: es) { return (m, es) }
        }
        return (mapping(for: .standard) ?? .standard, .standard)
    }

    private func save() {
        JSONStorage.save(profiles, to: file)
        NotificationCenter.default.post(name: ControllerProfiles.didChange, object: self)
    }
}
