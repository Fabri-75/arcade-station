import Foundation

/// Stati salvati e screenshot di un gioco (nelle cartelle di ARCADE STATION, ordinate per core da RetroArch).
enum SaveData {
    struct State {
        let url: URL
        let slot: Int
        let date: Date
        var thumbnail: URL? {
            let t = URL(fileURLWithPath: url.path + ".png")
            return FileManager.default.fileExists(atPath: t.path) ? t : nil
        }
    }

    struct Screenshot {
        let url: URL
        let date: Date
    }

    /// Nome base usato da RetroArch: il nome del file del gioco senza estensione.
    static func baseName(of game: Game) -> String? {
        guard let path = game.romPath else { return nil }
        return URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    }

    /// Slot dal nome del file: "gioco.state" = 0, "gioco.state12" = 12; nil per altri file.
    static func slot(fileName: String, base: String) -> Int? {
        let prefix = base + ".state"
        guard fileName.hasPrefix(prefix) else { return nil }
        let rest = fileName.dropFirst(prefix.count)
        if rest.isEmpty { return 0 }
        guard rest.allSatisfy({ $0.isNumber }) else { return nil }
        return Int(rest)
    }

    static func states(for game: Game, in dir: URL = RetroArchConfig.statesDirectory) -> [State] {
        guard let base = baseName(of: game) else { return [] }
        return files(in: dir).compactMap { url -> State? in
            guard let s = slot(fileName: url.lastPathComponent, base: base) else { return nil }
            return State(url: url, slot: s, date: modified(url))
        }.sorted { $0.date > $1.date }
    }

    static func screenshots(for game: Game, in dir: URL = RetroArchConfig.screenshotsDirectory) -> [Screenshot] {
        guard let base = baseName(of: game) else { return [] }
        return files(in: dir).filter {
            $0.pathExtension.lowercased() == "png" && $0.lastPathComponent.hasPrefix(base + "-")
        }.map { Screenshot(url: $0, date: modified($0)) }.sorted { $0.date > $1.date }
    }

    static func delete(_ state: State) {
        try? FileManager.default.trashItem(at: state.url, resultingItemURL: nil)
        if let t = state.thumbnail { try? FileManager.default.trashItem(at: t, resultingItemURL: nil) }
    }

    private static func files(in dir: URL) -> [URL] {
        guard let e = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: [.contentModificationDateKey],
                                                     options: [.skipsHiddenFiles]) else { return [] }
        return e.compactMap { $0 as? URL }
    }

    private static func modified(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }
}
