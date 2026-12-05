import Foundation

/// Database dei giochi conosciuti (generato da scripts/gen_catalog.py, incluso nell'app).
final class GameCatalog {
    struct RomFile {
        let crc: UInt32
        let size: UInt64
        let name: String
        let merged: Bool       // presente nel set padre/BIOS
    }

    struct ArcadeEntry {
        let name: String
        let title: String
        let year: String
        let manufacturer: String
        let genre: Genre
        let parent: String?    // cloneof
        let romOf: String?     // set da cui eredita ROM (padre o BIOS)
        let isBios: Bool
        let history: String?
        let roms: [RomFile]
    }

    let fbneo: [String: ArcadeEntry]
    let mame: [String: ArcadeEntry]
    let c64: [UInt32: String]

    static let empty = GameCatalog(fbneo: [:], mame: [:], c64: [:])

    init(fbneo: [String: ArcadeEntry], mame: [String: ArcadeEntry], c64: [UInt32: String]) {
        self.fbneo = fbneo; self.mame = mame; self.c64 = c64
    }

    enum LoadError: Error { case missing, corrupt }

    /// Carica il catalogo dal bundle dell'app (Resources/catalog.bin, deflate raw).
    static func loadBundled() throws -> GameCatalog {
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "bin") else { throw LoadError.missing }
        let packed = try Data(contentsOf: url)
        guard let raw = try? (packed as NSData).decompressed(using: .zlib) as Data else { throw LoadError.corrupt }
        return try load(json: raw)
    }

    static func load(json: Data) throws -> GameCatalog {
        guard let root = try JSONSerialization.jsonObject(with: json) as? [String: Any] else { throw LoadError.corrupt }
        func arcade(_ key: String) -> [String: ArcadeEntry] {
            var out: [String: ArcadeEntry] = [:]
            for case let g as [String: Any] in (root[key] as? [Any]) ?? [] {
                guard let name = g["n"] as? String else { continue }
                let roms: [RomFile] = ((g["r"] as? [[Any]]) ?? []).compactMap { r in
                    guard r.count >= 4, let crc = (r[0] as? NSNumber)?.uint32Value,
                          let size = (r[1] as? NSNumber)?.uint64Value, let file = r[2] as? String else { return nil }
                    return RomFile(crc: crc, size: size, name: file, merged: ((r[3] as? NSNumber)?.intValue ?? 0) != 0)
                }
                out[name] = ArcadeEntry(
                    name: name, title: (g["t"] as? String) ?? name, year: (g["y"] as? String) ?? "",
                    manufacturer: (g["m"] as? String) ?? "", genre: Genre(rawValue: (g["g"] as? String) ?? "") ?? .classic,
                    parent: g["c"] as? String, romOf: g["o"] as? String, isBios: ((g["b"] as? NSNumber)?.intValue ?? 0) != 0,
                    history: g["h"] as? String, roms: roms)
            }
            return out
        }
        var c64: [UInt32: String] = [:]
        for case let pair as [Any] in (root["c64"] as? [Any]) ?? [] {
            if pair.count == 2, let crc = (pair[0] as? NSNumber)?.uint32Value, let name = pair[1] as? String { c64[crc] = name }
        }
        return GameCatalog(fbneo: arcade("fbneo"), mame: arcade("mame2003plus"), c64: c64)
    }

    /// Insieme dei nomi di set che sono BIOS (in uno qualsiasi dei due database).
    lazy var biosNames: Set<String> = {
        Set(fbneo.values.filter { $0.isBios }.map { $0.name } + mame.values.filter { $0.isBios }.map { $0.name })
    }()

    func isKnownArcadeSet(_ name: String) -> Bool { fbneo[name] != nil || mame[name] != nil }
}
