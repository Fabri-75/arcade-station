import Foundation

/// Risultato di una scansione delle cartelle ROM.
struct ScanReport: Codable {
    struct BiosInfo: Codable, Hashable {
        let name: String
        let title: String
        let present: Bool
        let neededBy: Int        // quanti giochi trovati lo richiedono
    }

    var date = Date()
    var folders: [String] = []
    var playable = 0
    var incomplete = 0
    var missingBios = 0
    var unverified = 0
    var bios: [BiosInfo] = []
    var unrecognized: [String] = []   // nomi file non riconosciuti (max 200)
    var errors: [String] = []
}

/// Scansione delle cartelle: riconosce set arcade (FBNeo / MAME 2003-Plus) e giochi C64,
/// verifica la completezza confrontando i CRC dell'indice ZIP con il catalogo.
final class RomScanner {
    static let c64Extensions: Set<String> = ["d64", "t64", "prg", "crt", "tap", "g64", "d71", "d81", "p00", "x64", "nib"]
    static let archiveExtensions: Set<String> = ["zip", "7z"]
    static let maxC64FileSize: UInt64 = 8 * 1024 * 1024

    private let catalog: GameCatalog
    private let fileManager = FileManager.default

    init(catalog: GameCatalog) { self.catalog = catalog }

    /// Esegue la scansione (chiamare fuori dal thread principale). `progress` riceve valori 0...1.
    func scan(folders: [URL], progress: ((Double, String) -> Void)? = nil) -> (games: [Game], report: ScanReport) {
        var report = ScanReport()
        report.folders = folders.map { $0.path }

        // 1. Elenco file (ricorsivo, max 4 livelli, niente file nascosti o pacchetti).
        var files: [URL] = []
        for folder in folders {
            guard let en = fileManager.enumerator(at: folder, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
                                                  options: [.skipsHiddenFiles, .skipsPackageDescendants]) else {
                report.errors.append("Cartella non leggibile: \(folder.path)")
                continue
            }
            for case let url as URL in en {
                if en.level > 4 { en.skipDescendants(); continue }
                if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true { files.append(url) }
            }
        }

        // 2. Indice degli archivi arcade per nome del set (il primo trovato vince).
        var archives: [String: URL] = [:]
        var zipContents: [String: [ZipDirectory.Entry]] = [:]
        var c64Candidates: [URL] = []
        var unrecognized: [String] = []

        for (i, url) in files.enumerated() {
            if i % 50 == 0 { progress?(0.6 * Double(i) / Double(max(files.count, 1)), url.lastPathComponent) }
            let ext = url.pathExtension.lowercased()
            let stem = url.deletingPathExtension().lastPathComponent.lowercased()
            if RomScanner.archiveExtensions.contains(ext) {
                if catalog.isKnownArcadeSet(stem) {
                    if archives[stem] == nil {
                        archives[stem] = url
                        if ext == "zip" { zipContents[stem] = (try? ZipDirectory(url: url))?.entries }
                    }
                } else if ext == "zip", let entries = try? ZipDirectory(url: url).entries,
                          entries.contains(where: { RomScanner.c64Extensions.contains(($0.name as NSString).pathExtension.lowercased()) }) {
                    c64Candidates.append(url)
                } else {
                    unrecognized.append(url.lastPathComponent)
                }
            } else if RomScanner.c64Extensions.contains(ext) {
                c64Candidates.append(url)
            } else if !["txt", "nfo", "dat", "ini", "jpg", "png", "pdf", "cfg", "xml", "md"].contains(ext) {
                unrecognized.append(url.lastPathComponent)
            }
        }

        // 3. Verifica dei set arcade.
        var games: [Game] = []
        var biosNeeded: [String: Int] = [:]
        let names = archives.keys.sorted()
        for (i, name) in names.enumerated() {
            if i % 25 == 0 { progress?(0.6 + 0.3 * Double(i) / Double(max(names.count, 1)), name) }
            guard !catalog.biosNames.contains(name), let url = archives[name] else { continue }
            guard let game = verifyArcade(set: name, url: url, archives: archives, contents: zipContents) else { continue }
            if let b = game.requiredBios { biosNeeded[b, default: 0] += 1 }
            games.append(game)
        }

        // 4. Giochi Commodore 64.
        for (i, url) in c64Candidates.enumerated() {
            if i % 25 == 0 { progress?(0.9 + 0.1 * Double(i) / Double(max(c64Candidates.count, 1)), url.lastPathComponent) }
            games.append(makeC64Game(url: url))
        }

        // 5. Rapporto.
        for g in games {
            switch g.status {
            case .ok: report.playable += 1
            case .incomplete, .unsupported: report.incomplete += 1
            case .missingBios: report.missingBios += 1
            case .unknown: report.unverified += 1
            }
        }
        report.bios = biosNeeded.keys.sorted().map { b in
            let title = catalog.fbneo[b]?.title ?? catalog.mame[b]?.title ?? b
            return ScanReport.BiosInfo(name: b, title: title, present: archives[b] != nil, neededBy: biosNeeded[b] ?? 0)
        }
        report.unrecognized = Array(unrecognized.sorted().prefix(200))
        progress?(1, "")
        return (games, report)
    }

    // MARK: - Arcade

    private struct Verification {
        let entry: GameCatalog.ArcadeEntry
        let emulator: EmulatorKind
        let missing: [GameCatalog.RomFile]
        let missingFromBios: Bool
        let bios: String?
        let verifiable: Bool
    }

    private func verifyArcade(set name: String, url: URL, archives: [String: URL],
                              contents: [String: [ZipDirectory.Entry]]) -> Game? {
        var results: [Verification] = []
        if let e = catalog.fbneo[name] { results.append(verify(e, in: catalog.fbneo, emulator: .fbneo, archives: archives, contents: contents)) }
        if let e = catalog.mame[name] { results.append(verify(e, in: catalog.mame, emulator: .mame, archives: archives, contents: contents)) }
        // Preferenza: set completo (FBNeo prima), poi quello con meno file mancanti.
        guard let best = results.min(by: { a, b in
            if a.missing.isEmpty != b.missing.isEmpty { return a.missing.isEmpty }
            if a.missing.count != b.missing.count { return a.missing.count < b.missing.count }
            return a.emulator == .fbneo && b.emulator != .fbneo
        }) else { return nil }

        let status: RomStatus
        if !best.verifiable { status = .unknown }
        else if best.missing.isEmpty { status = .ok }
        // BIOS presente ma con qualche variante regionale mancante: l'emulatore usa quella disponibile.
        else if best.missingFromBios, let b = best.bios, archives[b] != nil { status = .ok }
        else if best.missingFromBios { status = .missingBios }
        else { status = .incomplete }

        let (title, variant) = RomScanner.splitTitle(best.entry.title)
        let e = best.entry
        let summary = e.history ?? RomScanner.italianSummary(title: title, entry: e)
        var options: [String: Int] = [:]
        for r in results { options[r.emulator.rawValue] = r.missing.count }
        var game = Game(id: "arcade:\(name)", title: title, variant: variant, year: e.year.isEmpty ? nil : e.year,
                    manufacturer: e.manufacturer.isEmpty ? nil : e.manufacturer, genre: e.genre, summary: summary,
                    emulator: best.emulator, status: status, romPath: url.path, coverPath: nil, platform: .arcade,
                    setName: name, parentSet: e.parent,
                    missingFiles: best.missing.isEmpty || status == .ok ? nil : Array(best.missing.prefix(20).map { $0.name }),
                    requiredBios: best.bios)
        game.emulatorOptions = options
        game.autoEmulator = best.emulator
        return game
    }

    private func verify(_ entry: GameCatalog.ArcadeEntry, in db: [String: GameCatalog.ArcadeEntry], emulator: EmulatorKind,
                        archives: [String: URL], contents: [String: [ZipDirectory.Entry]]) -> Verification {
        // Catena di eredità: set stesso → padre → BIOS (max 4 livelli).
        var chain: [String] = [entry.name]
        var bios: String?
        var cursor = entry.romOf ?? entry.parent
        while let c = cursor, chain.count < 5, !chain.contains(c) {
            chain.append(c)
            if db[c]?.isBios == true { bios = c }
            cursor = db[c]?.romOf ?? db[c]?.parent
        }

        // Se un archivio della catena non è leggibile (es. .7z) non possiamo verificare.
        let present = chain.filter { archives[$0] != nil }
        if present.contains(where: { contents[$0] == nil }) {
            return Verification(entry: entry, emulator: emulator, missing: [], missingFromBios: false, bios: bios, verifiable: false)
        }

        var available = Set<UInt32>()
        for set in present { for f in contents[set] ?? [] { available.insert(f.crc) } }
        let biosCRCs = Set((bios.flatMap { db[$0]?.roms } ?? []).map { $0.crc })

        let missing = entry.roms.filter { $0.crc != 0 && !available.contains($0.crc) }
        let missingFromBios = !missing.isEmpty && missing.allSatisfy { biosCRCs.contains($0.crc) }
        return Verification(entry: entry, emulator: emulator, missing: missing, missingFromBios: missingFromBios,
                            bios: bios, verifiable: true)
    }

    /// Descrizione di riserva quando history.dat non ha testo per il gioco.
    static func italianSummary(title: String, entry e: GameCatalog.ArcadeEntry) -> String {
        var s = "\(title): gioco arcade"
        if e.genre != .classic { s += " (\(e.genre.displayName.lowercased()))" }
        if !e.manufacturer.isEmpty { s += " di \(e.manufacturer)" }
        if !e.year.isEmpty { s += ", uscito nel \(e.year)" }
        return s + "."
    }

    /// "Street Fighter II: The World Warrior (World 910522)" → ("Street Fighter II: The World Warrior", "World 910522")
    static func splitTitle(_ full: String) -> (String, String?) {
        guard full.hasSuffix(")"), let open = full.range(of: " (", options: .backwards) else { return (full, nil) }
        let title = String(full[..<open.lowerBound]).trimmingCharacters(in: .whitespaces)
        let variant = String(full[open.upperBound..<full.index(before: full.endIndex)])
        return title.isEmpty ? (full, nil) : (title, variant)
    }

    // MARK: - Commodore 64

    private func makeC64Game(url: URL) -> Game {
        var crc: UInt32?
        if url.pathExtension.lowercased() == "zip" {
            let entries = (try? ZipDirectory(url: url).entries) ?? []
            crc = entries.first { RomScanner.c64Extensions.contains(($0.name as NSString).pathExtension.lowercased()) }?.crc
        } else if let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, UInt64(size) <= RomScanner.maxC64FileSize,
                  let data = try? Data(contentsOf: url, options: .mappedIfSafe) {
            crc = CRC32.checksum(data)
        }
        let known = crc.flatMap { catalog.c64[$0] }
        let rawName = known ?? url.deletingPathExtension().lastPathComponent
        let (title, variant) = RomScanner.cleanC64Name(rawName)
        let id = crc.map { String(format: "c64:%08x", $0) } ?? "c64:" + url.path
        return Game(id: id, title: title, variant: variant, year: nil, manufacturer: nil, genre: .classic,
                    summary: known != nil ? "Gioco per Commodore 64 riconosciuto nel database libretro."
                                          : "Gioco per Commodore 64 (titolo ricavato dal nome del file).",
                    emulator: .vice, status: .ok, romPath: url.path, coverPath: nil, platform: .c64)
    }

    /// "Giana Sisters (Europe) [cr]" → ("Giana Sisters", "Europe")
    static func cleanC64Name(_ raw: String) -> (String, String?) {
        var name = raw.replacingOccurrences(of: "_", with: " ")
        name = name.replacingOccurrences(of: "\\[[^\\]]*\\]", with: "", options: .regularExpression)
        var variant: String?
        if let r = name.range(of: "\\(([^)]*)\\)", options: .regularExpression) {
            variant = String(name[r]).trimmingCharacters(in: CharacterSet(charactersIn: "()"))
            name = name.replacingOccurrences(of: "\\([^)]*\\)", with: "", options: .regularExpression)
        }
        name = name.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        return (name.isEmpty ? raw : name, variant)
    }
}
