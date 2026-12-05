import Foundation

/// Installa RetroArch e i core inclusi nell'app in ~/Library/Application Support/ArcadeStation/Emulators.
/// Copiandoli fuori dal pacchetto dell'app evitiamo i blocchi di Gatekeeper sugli eseguibili annidati
/// (quarantena / "App Translocation") e possiamo aggiornarli in modo indipendente.
enum EmulatorInstaller {
    enum InstallError: LocalizedError {
        case notBundled
        case copyFailed(String)
        var errorDescription: String? {
            switch self {
            case .notBundled: return "L'emulatore non è incluso in questa versione dell'app."
            case .copyFailed(let m): return "Installazione dell'emulatore non riuscita: \(m)"
            }
        }
    }

    static var bundledDirectory: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("Emulators", isDirectory: true)
    }

    static var installDirectory: URL { AppPaths.supportDirectory.appendingPathComponent("Emulators", isDirectory: true) }
    static var retroArchApp: URL { installDirectory.appendingPathComponent("RetroArch.app", isDirectory: true) }
    static var retroArchBinary: URL { retroArchApp.appendingPathComponent("Contents/MacOS/RetroArch") }
    static var coresDirectory: URL { installDirectory.appendingPathComponent("cores", isDirectory: true) }
    static var assetsDirectory: URL { installDirectory.appendingPathComponent("assets", isDirectory: true) }

    static func coreURL(for emulator: EmulatorKind) -> URL {
        let name: String
        switch emulator {
        case .fbneo: name = "fbneo_libretro.dylib"
        case .mame:  name = "mame2003_plus_libretro.dylib"
        case .vice:  name = "vice_x64sc_libretro.dylib"
        }
        return coresDirectory.appendingPathComponent(name)
    }

    private static func version(at dir: URL) -> String? {
        try? String(contentsOf: dir.appendingPathComponent("VERSION"), encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static var isInstalled: Bool {
        guard let bundled = bundledDirectory, let v = version(at: bundled) else {
            return FileManager.default.isExecutableFile(atPath: retroArchBinary.path)
        }
        return version(at: installDirectory) == v && FileManager.default.isExecutableFile(atPath: retroArchBinary.path)
    }

    /// Installa o aggiorna se necessario (chiamare fuori dal thread principale).
    static func ensureInstalled() throws {
        if isInstalled { return }
        guard let bundled = bundledDirectory, FileManager.default.fileExists(atPath: bundled.path) else { throw InstallError.notBundled }
        let fm = FileManager.default
        let staging = AppPaths.supportDirectory.appendingPathComponent("Emulators.installing", isDirectory: true)
        AppLog.write("Installazione emulatore \(version(at: bundled) ?? "?") in \(installDirectory.path)")
        do {
            try? fm.removeItem(at: staging)
            try fm.copyItem(at: bundled, to: staging)
            clearQuarantine(in: staging)
            try? fm.removeItem(at: installDirectory)
            try fm.moveItem(at: staging, to: installDirectory)
        } catch {
            try? fm.removeItem(at: staging)
            AppLog.write("Installazione emulatore fallita: \(error.localizedDescription)")
            throw InstallError.copyFailed(error.localizedDescription)
        }
        AppLog.write("Emulatore installato")
    }

    /// Rimuove l'attributo di quarantena da tutti i file copiati.
    private static func clearQuarantine(in dir: URL) {
        let attr = "com.apple.quarantine"
        removexattr(dir.path, attr, XATTR_NOFOLLOW)
        guard let en = FileManager.default.enumerator(atPath: dir.path) else { return }
        for case let rel as String in en {
            removexattr(dir.appendingPathComponent(rel).path, attr, XATTR_NOFOLLOW)
        }
    }
}
