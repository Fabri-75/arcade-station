import Foundation

/// Percorsi locali dell'app: tutto sta in ~/Library/Application Support/ArcadeStation.
enum AppPaths {
    static var supportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("ArcadeStation", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var libraryFile: URL { supportDirectory.appendingPathComponent("library.json") }
    static var userDataFile: URL { supportDirectory.appendingPathComponent("userdata.json") }
    static var scanReportFile: URL { supportDirectory.appendingPathComponent("scan-report.json") }

    /// Cartella ROM proposta di default: ~/ARCADE STATION/ROM
    /// (non in Documenti/Scrivania/Download, che su Catalina richiedono un permesso di privacy).
    static var defaultRomFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("ARCADE STATION", isDirectory: true).appendingPathComponent("ROM", isDirectory: true)
    }
}

enum JSONStorage {
    static func load<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            NSLog("ArcadeStation: file non leggibile %@ (%@) — ne conservo una copia", url.path, "\(error)")
            let backup = url.appendingPathExtension("corrotto")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.copyItem(at: url, to: backup)
            return nil
        }
    }

    /// Scrittura atomica: un crash non lascia mai un file a metà.
    static func save<T: Encodable>(_ value: T, to url: URL) {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            NSLog("ArcadeStation: salvataggio fallito %@ (%@)", url.path, "\(error)")
        }
    }
}
