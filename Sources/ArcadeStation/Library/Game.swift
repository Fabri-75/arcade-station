import Foundation

/// Generi visibili nell'interfaccia.
enum Genre: String, CaseIterable, Codable {
    case fighting, beatEmUp, platform, racing, shooter, sports, puzzle, classic

    var displayName: String {
        switch self {
        case .fighting: return "Picchiaduro"
        case .beatEmUp: return "Beat 'em up"
        case .platform: return "Platform"
        case .racing:   return "Corse"
        case .shooter:  return "Sparatutto"
        case .sports:   return "Sport"
        case .puzzle:   return "Puzzle"
        case .classic:  return "Classici arcade"
        }
    }
}

/// Emulatore che esegue il gioco.
enum EmulatorKind: String, Codable {
    case mame, fbneo

    var displayName: String {
        switch self {
        case .mame:  return "MAME"
        case .fbneo: return "FinalBurn Neo"
        }
    }
}

/// Stato del set di ROM dopo la verifica.
enum RomStatus: String, Codable {
    case ok, incomplete, missingBios, unsupported, unknown

    var displayName: String {
        switch self {
        case .ok:          return "Pronto"
        case .incomplete:  return "ROM incompleta"
        case .missingBios: return "BIOS mancante"
        case .unsupported: return "Non compatibile"
        case .unknown:     return "Da verificare"
        }
    }

    var isPlayable: Bool { self == .ok }
}

/// Un gioco della libreria. `id` è il nome breve del set (es. "gridlee").
struct Game: Codable, Hashable {
    let id: String
    var title: String
    var year: String?
    var manufacturer: String?
    var genre: Genre
    var summary: String
    var emulator: EmulatorKind
    var status: RomStatus
    var romPath: String?
    var coverPath: String?
    /// true solo per le voci fittizie usate per provare l'interfaccia.
    var isPreview: Bool = false
}
