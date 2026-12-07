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
        case .classic:  return "Classici"
        }
    }
}

/// Sistema originale del gioco.
enum Platform: String, CaseIterable, Codable {
    case arcade, c64
    case ps1
    case nes, snes, n64, gb, gbc, gba, nds
    case sms, megadrive, gamegear

    var displayName: String {
        switch self {
        case .arcade:    return "Arcade"
        case .c64:       return "Commodore 64"
        case .ps1:       return "PlayStation"
        case .nes:       return "NES"
        case .snes:      return "Super Nintendo"
        case .n64:       return "Nintendo 64"
        case .gb:        return "Game Boy"
        case .gbc:       return "Game Boy Color"
        case .gba:       return "Game Boy Advance"
        case .nds:       return "Nintendo DS"
        case .sms:       return "Sega Master System"
        case .megadrive: return "Sega Mega Drive"
        case .gamegear:  return "Sega Game Gear"
        }
    }

    var group: PlatformGroup {
        switch self {
        case .arcade: return .arcade
        case .c64: return .c64
        case .ps1: return .playstation
        case .nes, .snes, .n64, .gb, .gbc, .gba, .nds: return .nintendo
        case .sms, .megadrive, .gamegear: return .sega
        }
    }

    /// Emulatore usato per le console (per arcade e C64 lo sceglie la scansione).
    var consoleEmulator: EmulatorKind? {
        switch self {
        case .arcade, .c64: return nil
        case .ps1: return .pcsx
        case .nes: return .nestopia
        case .snes: return .snes9x
        case .n64: return .mupen64
        case .gb, .gbc: return .gambatte
        case .gba: return .mgba
        case .nds: return .desmume
        case .sms, .megadrive, .gamegear: return .genesisPlus
        }
    }

    /// Estensioni dei file di gioco delle console (le immagini disco .bin/.img si aprono tramite il .cue).
    var fileExtensions: Set<String> {
        switch self {
        case .arcade, .c64: return []
        case .ps1: return ["cue", "chd", "pbp", "m3u"]
        case .nes: return ["nes", "unf", "unif"]
        case .snes: return ["sfc", "smc"]
        case .n64: return ["n64", "z64", "v64"]
        case .gb: return ["gb"]
        case .gbc: return ["gbc"]
        case .gba: return ["gba"]
        case .nds: return ["nds"]
        case .sms: return ["sms"]
        case .megadrive: return ["md", "gen", "smd"]
        case .gamegear: return ["gg"]
        }
    }

    /// Estensione → console.
    static let byExtension: [String: Platform] = {
        var m: [String: Platform] = [:]
        for p in allCases { for e in p.fileExtensions { m[e] = p } }
        return m
    }()
}

/// Gruppi di sistemi per i filtri della libreria.
enum PlatformGroup: String, CaseIterable {
    case arcade, c64, playstation, nintendo, sega
    var displayName: String {
        switch self {
        case .arcade: return "Arcade"
        case .c64: return "Commodore 64"
        case .playstation: return "PlayStation"
        case .nintendo: return "Nintendo"
        case .sega: return "Sega"
        }
    }
}

/// Emulatore (core) che esegue il gioco.
enum EmulatorKind: String, Codable, CaseIterable {
    case fbneo
    case mame          // MAME 2003-Plus
    case vice          // VICE, Commodore 64
    case pcsx          // PCSX ReARMed, PlayStation
    case nestopia      // NES
    case snes9x        // Super Nintendo
    case mupen64       // Mupen64Plus-Next, Nintendo 64
    case gambatte      // Game Boy / Color
    case mgba          // Game Boy Advance
    case desmume       // Nintendo DS
    case genesisPlus   // Genesis Plus GX: Master System, Mega Drive, Game Gear
    case swanstation   // SwanStation: PlayStation in alta definizione (serve il BIOS)

    var displayName: String {
        switch self {
        case .fbneo: return "FinalBurn Neo"
        case .mame:  return "MAME 2003-Plus"
        case .vice:  return "VICE (C64)"
        case .pcsx:  return "PCSX ReARMed (PlayStation)"
        case .nestopia: return "Nestopia (NES)"
        case .snes9x: return "Snes9x (Super Nintendo)"
        case .mupen64: return "Mupen64Plus-Next (N64)"
        case .gambatte: return "Gambatte (Game Boy)"
        case .mgba: return "mGBA (Game Boy Advance)"
        case .desmume: return "DeSmuME (Nintendo DS)"
        case .genesisPlus: return "Genesis Plus GX (Sega)"
        case .swanstation: return "SwanStation (PlayStation HD)"
        }
    }

    /// Nome del core libretro (file .dylib senza "_libretro.dylib").
    var coreName: String {
        switch self {
        case .fbneo: return "fbneo"
        case .mame: return "mame2003_plus"
        case .vice: return "vice_x64sc"
        case .pcsx: return "pcsx_rearmed"
        case .nestopia: return "nestopia"
        case .snes9x: return "snes9x"
        case .mupen64: return "mupen64plus_next"
        case .gambatte: return "gambatte"
        case .mgba: return "mgba"
        case .desmume: return "desmume"
        case .genesisPlus: return "genesis_plus_gx"
        case .swanstation: return "swanstation"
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
