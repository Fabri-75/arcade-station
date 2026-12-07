import Foundation

/// Copia file ROM scelti dall'utente nella cartella ROM principale, in modo sicuro:
/// solo estensioni ammesse, niente sovrascritture, niente collegamenti simbolici.
enum RomImporter {
    struct Result {
        var copied: [String] = []
        var skippedExisting: [String] = []
        var rejected: [String] = []
        var failed: [String] = []
    }

    static var allowedExtensions: Set<String> {
        RomScanner.archiveExtensions.union(RomScanner.c64Extensions)
            .union(Platform.byExtension.keys)
            .union(["bin", "img", "iso", "sub", "sbi"])   // tracce dei dischi PlayStation e BIOS
    }

    static func importFiles(_ urls: [URL], into folder: URL) -> Result {
        var result = Result()
        let fm = FileManager.default
        for src in urls {
            let name = src.lastPathComponent
            let values = try? src.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values?.isRegularFile == true, values?.isSymbolicLink != true,
                  allowedExtensions.contains(src.pathExtension.lowercased()) else {
                result.rejected.append(name); continue
            }
            let dst = folder.appendingPathComponent(name)
            // Evita di uscire dalla cartella di destinazione con nomi strani.
            guard dst.standardizedFileURL.deletingLastPathComponent().path == folder.standardizedFileURL.path else {
                result.rejected.append(name); continue
            }
            if fm.fileExists(atPath: dst.path) { result.skippedExisting.append(name); continue }
            do {
                try fm.copyItem(at: src, to: dst)
                result.copied.append(name)
            } catch {
                result.failed.append(name)
            }
        }
        return result
    }
}
