import Foundation

/// BIOS della PlayStation nella cartella di sistema dell'emulatore (copiati dalla scansione delle ROM).
enum PS1Bios {
    /// Nomi che SwanStation cerca per regione: USA, Giappone, Europa.
    static let swanstationNames = ["scph5501.bin", "scph5500.bin", "scph5502.bin"]

    static func found(in system: URL) -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: system.path)) ?? []
        return names.filter { RomScanner.ps1BiosNames.contains($0.lowercased()) }.sorted()
    }

    /// Prepara i nomi richiesti da SwanStation copiando un BIOS presente (il controllo di regione è disattivato,
    /// quindi un solo BIOS basta per i giochi di tutte le regioni). Restituisce false se non c'è nessun BIOS.
    @discardableResult
    static func prepareForSwanStation(system: URL) -> Bool {
        let present = found(in: system)
        guard let source = present.first(where: { swanstationNames.contains($0.lowercased()) }) ?? present.first else { return false }
        let fm = FileManager.default
        for n in swanstationNames where !fm.fileExists(atPath: system.appendingPathComponent(n).path) {
            try? fm.copyItem(at: system.appendingPathComponent(source), to: system.appendingPathComponent(n))
        }
        return true
    }
}
