import Foundation

/// Impostazioni di gioco valide per tutti i giochi: filtro video, schermo, volume, scorciatoie dal pad.
enum GameSettings {
    /// Filtri video (shader GLSL inclusi in RetroArch, leggeri abbastanza per la Iris Pro dell'iMac 2013).
    enum VideoFilter: String, CaseIterable {
        case auto, none, smooth, scanlines, crtEasymode, crtGeom, crtLottes

        /// Filtri veri e propri, nell'ordine in cui si scorrono durante il gioco (SHARE + R2).
        static let concrete: [VideoFilter] = [.none, .smooth, .scanlines, .crtEasymode, .crtGeom, .crtLottes]

        var title: String {
            switch self {
            case .auto: return "Automatico – il migliore per ogni sistema"
            case .none: return "Nessuno – pixel nitidi"
            case .smooth: return "Morbido – pixel ammorbiditi"
            case .scanlines: return "Scanline"
            case .crtEasymode: return "CRT leggero"
            case .crtGeom: return "CRT con schermo curvo"
            case .crtLottes: return "CRT arcade (maschera a fosfori)"
            }
        }

        /// Percorso relativo alla cartella degli shader.
        var presetPath: String? {
            switch self {
            case .auto, .none: return nil
            case .smooth: return "arcade-station/morbido.glslp"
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

    /// Qualità video della PlayStation: emulatore originale (PCSX ReARMed, funziona anche senza BIOS)
    /// oppure SwanStation in alta definizione (grafica 3D a 2× o 3×, poligoni stabili), che richiede un BIOS originale.
    enum PS1Quality: String, CaseIterable {
        case original, hd2x, hd3x
        var title: String {
            switch self {
            case .original: return "Originale (PCSX ReARMed, anche senza BIOS)"
            case .hd2x: return "Alta definizione 2× (SwanStation, serve il BIOS)"
            case .hd3x: return "Alta definizione 3× (SwanStation, serve il BIOS)"
            }
        }
        var scale: Int { self == .hd3x ? 3 : 2 }
    }

    static var ps1Quality: PS1Quality {
        get { PS1Quality(rawValue: d.string(forKey: "ps1Quality") ?? "") ?? .hd2x }
        set { d.set(newValue.rawValue, forKey: "ps1Quality") }
    }

    /// Opzioni di SwanStation (nomi dei BIOS: quelli preparati da PS1Bios nella cartella di sistema).
    static func swanstationCoreOptions(_ q: PS1Quality = ps1Quality) -> [String: String] {
        [
            "swanstation_GPU_Renderer": "OpenGL",
            "swanstation_GPU_ResolutionScale": "\(q.scale)",
            "swanstation_GPU_TrueColor": "true",
            "swanstation_GPU_PGXPEnable": "true",
            "swanstation_GPU_TextureFilter": "Nearest",
            "swanstation_CPU_ExecutionMode": "Recompiler",
            "swanstation_CDROM_RegionCheck": "false",
            "swanstation_BIOS_PathNTSCU": "scph5501.bin",
            "swanstation_BIOS_PathNTSCJ": "scph5500.bin",
            "swanstation_BIOS_PathPAL": "scph5502.bin",
        ]
    }

    /// Opzioni del core Mupen64Plus-Next per la resa scelta.
    static func n64CoreOptions(_ r: N64Renderer = n64Renderer) -> [String: String] {
        r == .gpu ? ["mupen64plus-rdp-plugin": "gliden64", "mupen64plus-rsp-plugin": "hle"]
                  : ["mupen64plus-rdp-plugin": "angrylion", "mupen64plus-rsp-plugin": "cxd4"]
    }

    static var videoFilter: VideoFilter {
        get { VideoFilter(rawValue: d.string(forKey: "videoFilter") ?? "") ?? .auto }
        set { d.set(newValue.rawValue, forKey: "videoFilter") }
    }

    /// Filtro consigliato per sistema: effetto CRT per arcade, computer e console da TV in 2D,
    /// "Morbido" per la grafica 3D (PS1, N64) e per gli schermi LCD delle portatili.
    static func recommendedFilter(for platform: Platform) -> VideoFilter {
        switch platform {
        case .arcade, .c64, .nes, .snes, .sms, .megadrive: return .crtEasymode
        case .ps1, .n64, .gb, .gbc, .gba, .nds, .gamegear: return .smooth
        }
    }

    /// Filtro scelto durante il gioco per un sistema (vale con "Automatico").
    static func filterOverride(for platform: Platform) -> VideoFilter? {
        (d.dictionary(forKey: "filterOverrides") as? [String: String])?[platform.rawValue].flatMap(VideoFilter.init(rawValue:))
    }

    static func setFilterOverride(_ f: VideoFilter?, for platform: Platform) {
        var m = (d.dictionary(forKey: "filterOverrides") as? [String: String]) ?? [:]
        m[platform.rawValue] = f?.rawValue
        d.set(m, forKey: "filterOverrides")
    }

    static func clearFilterOverrides() { d.removeObject(forKey: "filterOverrides") }

    /// Filtro da usare per un gioco del sistema dato.
    static func effectiveFilter(for platform: Platform, setting: VideoFilter = videoFilter) -> VideoFilter {
        guard setting == .auto else { return setting }
        return filterOverride(for: platform) ?? recommendedFilter(for: platform)
    }

    /// Filtro successivo nella lista (per SHARE + R2 durante il gioco).
    static func nextFilter(after f: VideoFilter) -> VideoFilter {
        let list = VideoFilter.concrete
        let i = list.firstIndex(of: f) ?? -1
        return list[(i + 1) % list.count]
    }

    /// Preset "Nitido" (per tornare a nessun filtro durante il gioco) e "Morbido": un solo passaggio con filtro lineare a tutta finestra (scritto da RetroArchConfig).
    static func presetText(stockShader: String, smooth: Bool) -> String {
        "shaders = 1\nshader0 = \"\(stockShader)\"\nfilter_linear0 = \(smooth)\nscale_type0 = viewport\n"
    }

    static let sharpPresetPath = "arcade-station/nitido.glslp"

    /// Percorso del preset da mandare a RetroArch durante il gioco (SET_SHADER).
    static func runtimePresetPath(_ f: VideoFilter, shaderDirectory: URL) -> String {
        shaderDirectory.appendingPathComponent(f.presetPath ?? sharpPresetPath).path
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

    static func retroArchEntries(volume: Int = volume, integer: Bool = integerScale) -> [String: String] {
        [
            "audio_volume": String(format: "%.1f", decibels(forPercent: volume)),
            "audio_mute_enable": volume <= 0 ? "true" : "false",
            // Sempre attivi: così il filtro si può cambiare durante il gioco (SHARE + R2).
            "video_shader_enable": "true",
            "video_scale_integer": integer ? "true" : "false",
            // Salvataggi di stato: ogni salvataggio crea un nuovo slot, il caricamento prende l'ultimo.
            "savestate_auto_index": "true",
            "savestate_max_keep": "20",
            "savestate_thumbnail_enable": "true",
        ]
    }

    /// Argomenti di avvio di RetroArch per il filtro scelto.
    static func launchArguments(shaderDirectory: URL, filter: VideoFilter) -> [String] {
        guard let rel = filter.presetPath else { return ["--set-shader", ""] }
        return ["--set-shader", shaderDirectory.appendingPathComponent(rel).path]
    }
}
