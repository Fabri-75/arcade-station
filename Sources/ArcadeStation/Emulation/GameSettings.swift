import Foundation

/// Impostazioni di gioco valide per tutti i giochi: filtro video, schermo, volume, scorciatoie dal pad.
enum GameSettings {
    /// Filtri video (shader GLSL inclusi in RetroArch, leggeri abbastanza per la Iris Pro dell'iMac 2013).
    enum VideoFilter: String, CaseIterable {
        case none, scanlines, crtEasymode, crtGeom, crtLottes

        var title: String {
            switch self {
            case .none: return "Nessuno – pixel nitidi"
            case .scanlines: return "Scanline"
            case .crtEasymode: return "CRT leggero"
            case .crtGeom: return "CRT con schermo curvo"
            case .crtLottes: return "CRT arcade (maschera a fosfori)"
            }
        }

        /// Percorso relativo alla cartella degli shader.
        var presetPath: String? {
            switch self {
            case .none: return nil
            case .scanlines: return "shaders_glsl/scanlines/scanline.glslp"
            case .crtEasymode: return "shaders_glsl/crt/crt-easymode.glslp"
            case .crtGeom: return "shaders_glsl/crt/crt-geom.glslp"
            case .crtLottes: return "shaders_glsl/crt/crt-lottes-fast.glslp"
            }
        }
    }

    private static let d = UserDefaults.standard

    /// Resa grafica del Nintendo 64: scheda video (GLideN64, veloce) o software (Angrylion, più lenta ma
    /// non dipende dalla scheda video). Si passa da sola al software se GLideN64 si chiude all'avvio.
    enum N64Renderer: String { case gpu, software }

    static var n64Renderer: N64Renderer {
        get { N64Renderer(rawValue: d.string(forKey: "n64Renderer") ?? "") ?? .gpu }
        set { d.set(newValue.rawValue, forKey: "n64Renderer") }
    }

    /// Opzioni del core Mupen64Plus-Next per la resa scelta.
    static func n64CoreOptions(_ r: N64Renderer = n64Renderer) -> [String: String] {
        r == .gpu ? ["mupen64plus-rdp-plugin": "gliden64", "mupen64plus-rsp-plugin": "hle"]
                  : ["mupen64plus-rdp-plugin": "angrylion", "mupen64plus-rsp-plugin": "cxd4"]
    }

    static var videoFilter: VideoFilter {
        get { VideoFilter(rawValue: d.string(forKey: "videoFilter") ?? "") ?? .none }
        set { d.set(newValue.rawValue, forKey: "videoFilter") }
    }

    /// Ingrandimento per multipli interi (pixel tutti uguali, con bordi neri).
    static var integerScale: Bool {
        get { d.bool(forKey: "integerScale") }
        set { d.set(newValue, forKey: "integerScale") }
    }

    /// Volume 0…100 (%).
    static var volume: Int {
        get { d.object(forKey: "volume") == nil ? 100 : max(0, min(100, d.integer(forKey: "volume"))) }
        set { d.set(max(0, min(100, newValue)), forKey: "volume") }
    }

    /// Scorciatoie con SHARE tenuto premuto (salva/carica stato, screenshot, pausa, volume).
    static var padShortcuts: Bool {
        get { d.object(forKey: "padShortcuts") == nil ? true : d.bool(forKey: "padShortcuts") }
        set { d.set(newValue, forKey: "padShortcuts") }
    }

    /// Volume in decibel per RetroArch (100% = 0 dB).
    static func decibels(forPercent p: Int) -> Double {
        p <= 0 ? -80 : 20 * log10(Double(p) / 100)
    }

    static func retroArchEntries(volume: Int = volume, filter: VideoFilter = videoFilter, integer: Bool = integerScale) -> [String: String] {
        [
            "audio_volume": String(format: "%.1f", decibels(forPercent: volume)),
            "audio_mute_enable": volume <= 0 ? "true" : "false",
            "video_shader_enable": filter == .none ? "false" : "true",
            "video_scale_integer": integer ? "true" : "false",
            // Salvataggi di stato: ogni salvataggio crea un nuovo slot, il caricamento prende l'ultimo.
            "savestate_auto_index": "true",
            "savestate_max_keep": "20",
            "savestate_thumbnail_enable": "true",
        ]
    }

    /// Argomenti di avvio di RetroArch per il filtro scelto.
    static func launchArguments(shaderDirectory: URL, filter: VideoFilter = videoFilter) -> [String] {
        guard let rel = filter.presetPath else { return ["--set-shader", ""] }
        return ["--set-shader", shaderDirectory.appendingPathComponent(rel).path]
    }
}
