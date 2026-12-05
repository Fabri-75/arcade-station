import AppKit

/// Registro diagnostico: ~/Library/Logs/ArcadeStation/arcadestation.log (max ~1 MB, ruotato).
enum AppLog {
    private static let queue = DispatchQueue(label: "arcadestation.log")

    static var fileURL: URL {
        let logs = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs/ArcadeStation", isDirectory: true)
        try? FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
        return logs.appendingPathComponent("arcadestation.log")
    }

    static func write(_ message: String) {
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(message)\n"
        NSLog("ArcadeStation: %@", message)
        queue.async {
            let url = fileURL
            if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
               let size = attrs[.size] as? NSNumber, size.intValue > 1_000_000 {
                let old = url.deletingPathExtension().appendingPathExtension("1.log")
                try? FileManager.default.removeItem(at: old)
                try? FileManager.default.moveItem(at: url, to: old)
            }
            if let h = try? FileHandle(forWritingTo: url) {
                h.seekToEndOfFile(); h.write(Data(line.utf8)); h.closeFile()
            } else {
                try? Data(line.utf8).write(to: url)
            }
        }
    }

    static func reveal() {
        write("Registro aperto dall'utente")
        queue.async { DispatchQueue.main.async { NSWorkspace.shared.open(fileURL) } }
    }
}
