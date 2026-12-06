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

/// Sistema originale del gioco.
enum Platform: String, CaseIterable, Codable {
    case arcade, c64

    var displayName: String {
        switch self {
        case .arcade: return "Arcade"
        case .c64:    return "Commodore 64"
        }
    }
}

/// Emulatore (core) che esegue il gioco.
enum EmulatorKind: String, Codable, CaseIterable {
    case fbneo
    case mame          // MAME 2003-Plus
    case vice          // VICE, Commodore 64

    var displayName: String {
        switch self {
        case .fbneo: return "FinalBurn Neo"
        case .mame:  return "MAME 2003-Plus"
        case .vice:  return "VICE (C64)"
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
        case .unknown:     return "Non verificabile"
        }
    }

    /// `unknown` (es. archivi .7z non ispezionabili) si lascia provare all'emulatore.
    var isPlayable: Bool { self == .ok || self == .unknown }
}

/// Un gioco della libreria. `id` è univoco: "arcade:sf2", "c64:<crc>".
struct Game: Codable, Hashable {
    let id: String
    var title: String
    var variant: String?            // es. "World 910522"
    var year: String?
    var manufacturer: String?
    var genre: Genre
    var summary: String
    var emulator: EmulatorKind
    var status: RomStatus
    var romPath: String?
    var coverPath: String?
    var isPreview: Bool = false
    var platform: Platform?         // nil nei dati salvati da versioni precedenti = arcade
    var setName: String?            // nome del set arcade (es. "sf2")
    var parentSet: String?          // set padre se è un clone
    var missingFiles: [String]?     // file ROM mancanti (max 20)
    var requiredBios: String?       // es. "neogeo"
    /// Emulatori arcade che conoscono questo set → numero di file diversi/mancanti per ciascuno.
    var emulatorOptions: [String: Int]?
    /// Emulatore scelto dalla scansione (quello usato con "Automatico").
    var autoEmulator: EmulatorKind?

    var system: Platform { platform ?? .arcade }

    enum CodingKeys: String, CodingKey {
        case id, title, variant, year, manufacturer, genre, summary, emulator, status, romPath, coverPath
        case isPreview, platform, setName, parentSet, missingFiles, requiredBios, emulatorOptions, autoEmulator
    }

    init(id: String, title: String, variant: String? = nil, year: String?, manufacturer: String?, genre: Genre,
         summary: String, emulator: EmulatorKind, status: RomStatus, romPath: String?, coverPath: String?,
         isPreview: Bool = false, platform: Platform? = .arcade, setName: String? = nil, parentSet: String? = nil,
         missingFiles: [String]? = nil, requiredBios: String? = nil) {
        self.id = id; self.title = title; self.variant = variant; self.year = year; self.manufacturer = manufacturer
        self.genre = genre; self.summary = summary; self.emulator = emulator; self.status = status
        self.romPath = romPath; self.coverPath = coverPath; self.isPreview = isPreview; self.platform = platform
        self.setName = setName; self.parentSet = parentSet; self.missingFiles = missingFiles; self.requiredBios = requiredBios
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        variant = try c.decodeIfPresent(String.self, forKey: .variant)
        year = try c.decodeIfPresent(String.self, forKey: .year)
        manufacturer = try c.decodeIfPresent(String.self, forKey: .manufacturer)
        genre = (try? c.decode(Genre.self, forKey: .genre)) ?? .classic
        summary = (try c.decodeIfPresent(String.self, forKey: .summary)) ?? ""
        emulator = (try? c.decode(EmulatorKind.self, forKey: .emulator)) ?? .fbneo
        status = (try? c.decode(RomStatus.self, forKey: .status)) ?? .unknown
        romPath = try c.decodeIfPresent(String.self, forKey: .romPath)
        coverPath = try c.decodeIfPresent(String.self, forKey: .coverPath)
        isPreview = (try c.decodeIfPresent(Bool.self, forKey: .isPreview)) ?? false
        platform = try? c.decodeIfPresent(Platform.self, forKey: .platform)
        setName = try c.decodeIfPresent(String.self, forKey: .setName)
        parentSet = try c.decodeIfPresent(String.self, forKey: .parentSet)
        missingFiles = try c.decodeIfPresent([String].self, forKey: .missingFiles)
        requiredBios = try c.decodeIfPresent(String.self, forKey: .requiredBios)
        emulatorOptions = try? c.decodeIfPresent([String: Int].self, forKey: .emulatorOptions)
        autoEmulator = try? c.decodeIfPresent(EmulatorKind.self, forKey: .autoEmulator)
    }
}
