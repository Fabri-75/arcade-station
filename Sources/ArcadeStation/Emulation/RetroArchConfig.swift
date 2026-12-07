import Foundation

/// Configurazione di RetroArch dedicata ad ARCADE STATION (non tocca eventuali installazioni dell'utente).
enum RetroArchConfig {
    static var baseDirectory: URL { dir("RetroArch") }
    static var configFile: URL { baseDirectory.appendingPathComponent("retroarch.cfg") }
    static var coreOptionsFile: URL { baseDirectory.appendingPathComponent("retroarch-core-options.cfg") }
    static var lastLogFile: URL { AppLog.fileURL.deletingLastPathComponent().appendingPathComponent("retroarch-ultima-partita.log") }

    static var savesDirectory: URL { dir("Salvataggi") }
    static var statesDirectory: URL { dir("Stati") }
    static var screenshotsDirectory: URL { dir("Screenshot") }
    static var systemDirectory: URL { dir("RetroArch/system") }

    /// Porta UDP dei comandi di rete di RetroArch (usata per uscire/mettere in pausa dal controller).
    static let commandPort = 55355

    private static func dir(_ name: String) -> URL {
        let d = AppPaths.supportDirectory.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    /// Scrive i file di configurazione (a ogni avvio di un gioco, così restano coerenti con l'app).
    static func write(settings: [String: String] = [:]) throws {
        var cfg: [String: String] = [
            // Video
            "video_driver": "gl",
            "video_fullscreen": "true",
            "video_windowed_fullscreen": "true",
            "video_vsync": "true",
            "video_smooth": "false",
            "video_font_enable": "true",
            // Menu e interfaccia di RetroArch ridotti al minimo (l'interfaccia è ARCADE STATION)
            "menu_driver": "rgui",
            "menu_show_online_updater": "false",
            "menu_show_core_updater": "false",
            "rgui_show_start_screen": "false",
            "pause_nonactive": "false",
            "config_save_on_exit": "false",
            "core_updater_buildbot_cores_url": "",
            "bundle_assets_extract_enable": "false",
            // Audio
            "audio_driver": "coreaudio",
            "audio_enable": "true",
            // Cartelle
            "savefile_directory": savesDirectory.path,
            "savestate_directory": statesDirectory.path,
            "screenshot_directory": screenshotsDirectory.path,
            "system_directory": systemDirectory.path,
            "core_options_path": coreOptionsFile.path,
            // Un solo file di opzioni per tutti i core: le impostazioni scritte dall'app valgono sempre.
            "global_core_options": "true",
            "libretro_directory": EmulatorInstaller.coresDirectory.path,
            "joypad_autoconfig_dir": EmulatorInstaller.assetsDirectory.appendingPathComponent("autoconfig").path,
            "libretro_info_path": EmulatorInstaller.assetsDirectory.appendingPathComponent("info").path,
            "video_shader_dir": EmulatorInstaller.assetsDirectory.appendingPathComponent("shaders").path,
            // Tutto il resto dentro la cartella di ARCADE STATION: RetroArch su Mac userebbe ~/Documents,
            // che su Catalina fa comparire una richiesta di permesso.
            "playlist_directory": dir("RetroArch/playlists").path,
            "content_database_path": dir("RetroArch/database").path,
            "cheat_database_path": dir("RetroArch/cheats").path,
            "cursor_directory": dir("RetroArch/cursors").path,
            "input_remapping_directory": dir("RetroArch/remaps").path,
            "rgui_config_directory": dir("RetroArch/config").path,
            "overlay_directory": dir("RetroArch/overlays").path,
            "assets_directory": dir("RetroArch/assets").path,
            "thumbnails_directory": dir("RetroArch/thumbnails").path,
            "cache_directory": dir("RetroArch/cache").path,
            "log_dir": dir("RetroArch/logs").path,
            "runtime_log_directory": dir("RetroArch/runtime").path,
            "recording_output_directory": dir("RetroArch/recordings").path,
            "recording_config_directory": dir("RetroArch/recordings").path,
            "audio_filter_dir": dir("RetroArch/filters/audio").path,
            "video_filter_dir": dir("RetroArch/filters/video").path,
            "core_assets_directory": dir("RetroArch/downloads").path,
            "content_favorites_path": dir("RetroArch/playlists").appendingPathComponent("favorites.lpl").path,
            "content_history_path": dir("RetroArch/playlists").appendingPathComponent("history.lpl").path,
            "content_image_history_path": dir("RetroArch/playlists").appendingPathComponent("images.lpl").path,
            "content_music_history_path": dir("RetroArch/playlists").appendingPathComponent("music.lpl").path,
            "content_video_history_path": dir("RetroArch/playlists").appendingPathComponent("video.lpl").path,
            "history_list_enable": "false",
            "content_runtime_log": "false",
            "sort_savefiles_enable": "true",
            "sort_savestates_enable": "true",
            // Tasti rapidi da tastiera
            "input_exit_emulator": "escape",
            "quit_press_twice": "false",
            "input_quit_press_twice": "false",
            "input_pause_toggle": "p",
            "input_save_state": "f2",
            "input_load_state": "f4",
            "input_screenshot": "f8",
            "input_menu_toggle": "f1",
            "input_volume_up": "f12",
            "input_volume_down": "f11",
            "input_audio_mute": "f10",
            "input_toggle_fullscreen": "f",
            "input_hold_fast_forward": "nul",
            "input_toggle_fast_forward": "nul",
            // Comandi di rete locali (solo localhost) per il controllo da ARCADE STATION
            "network_cmd_enable": "true",
            "network_cmd_port": "\(commandPort)",
            // Notifiche
            "notification_show_config_override_load": "false",
            "notification_show_remap_load": "false",
            "notification_show_autoconfig": "true",
        ]
        for (k, v) in ControllerSettings.retroArchEntries() { cfg[k] = v }
        for (k, v) in GameSettings.retroArchEntries() { cfg[k] = v }
        for (k, v) in settings { cfg[k] = v }
        try serialize(cfg).write(to: configFile, atomically: true, encoding: .utf8)
        writeOwnPresets()

        // Opzioni dei core: niente schermate di avviso, C64 con avvio automatico.
        var options = readOptions()
        let defaults: [String: String] = [
            "mame2003-plus_skip_disclaimer": "enabled",
            "mame2003-plus_skip_warnings": "enabled",
            "vice_autostart": "enabled",
            "vice_joyport": "2",
        ]
        for (k, v) in defaults where options[k] == nil { options[k] = v }
        for (k, v) in GameSettings.n64CoreOptions() { options[k] = v }
        for (k, v) in GameSettings.swanstationCoreOptions() { options[k] = v }
        try serialize(options).write(to: coreOptionsFile, atomically: true, encoding: .utf8)
    }

    /// Preset di ARCADE STATION nella cartella degli shader: "Morbido" (filtro lineare) e "Nitido" (nessun filtro).
    static func writeOwnPresets() {
        let shaders = EmulatorInstaller.assetsDirectory.appendingPathComponent("shaders", isDirectory: true)
        let stock = shaders.appendingPathComponent("shaders_glsl/stock.glsl").path
        let dir = shaders.appendingPathComponent("arcade-station", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? GameSettings.presetText(stockShader: stock, smooth: true)
            .write(to: shaders.appendingPathComponent(GameSettings.VideoFilter.smooth.presetPath!), atomically: true, encoding: .utf8)
        try? GameSettings.presetText(stockShader: stock, smooth: false)
            .write(to: shaders.appendingPathComponent(GameSettings.sharpPresetPath), atomically: true, encoding: .utf8)
    }

    private static func readOptions() -> [String: String] {
        guard let text = try? String(contentsOf: coreOptionsFile, encoding: .utf8) else { return [:] }
        var out: [String: String] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2 else { continue }
            out[parts[0]] = parts[1].trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        }
        return out
    }

    private static func serialize(_ dict: [String: String]) -> String {
        dict.keys.sorted().map { k in
            let v = dict[k]!.replacingOccurrences(of: "\"", with: "")
            return "\(k) = \"\(v)\""
        }.joined(separator: "\n") + "\n"
    }
}
