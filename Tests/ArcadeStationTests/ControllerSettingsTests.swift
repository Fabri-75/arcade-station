import XCTest
@testable import ArcadeStation

final class ControllerSettingsTests: XCTestCase {
    func testRetroArchUsesNetworkGamepadForTwoPlayers() {
        let e = ControllerSettings.retroArchEntries(quit: .optionsShare)
        XCTAssertEqual(e["network_remote_enable"], "true")
        XCTAssertEqual(e["network_remote_enable_user_p1"], "true")
        XCTAssertEqual(e["network_remote_enable_user_p2"], "true")
        XCTAssertEqual(e["network_remote_base_port"], "55400")
        XCTAssertEqual(e["input_quit_gamepad_combo"], "0")
    }

    func testPacketLayoutMatchesRetroArchRemoteMessage() {
        let p = ControllerBridge.packet(user: 1, id: 8, pressed: true)
        XCTAssertEqual(p.count, 20)
        XCTAssertEqual(Array(p[0..<4]), [1, 0, 0, 0])   // port
        XCTAssertEqual(Array(p[4..<8]), [1, 0, 0, 0])   // RETRO_DEVICE_JOYPAD
        XCTAssertEqual(Array(p[12..<16]), [8, 0, 0, 0]) // id
        XCTAssertEqual(Array(p[16..<18]), [1, 0])       // stato
    }

    func testQuitCombosUsePhysicalButtons() {
        func bits(_ p: [PadButton]) -> UInt16 { p.reduce(0) { $0 | $1.bit } }
        XCTAssertEqual(ControllerBridge.quitComboHoldTime(physical: bits([.options, .share]), combo: .optionsShare), 1.0)
        XCTAssertNil(ControllerBridge.quitComboHoldTime(physical: bits([.options]), combo: .optionsShare))
        XCTAssertEqual(ControllerBridge.quitComboHoldTime(physical: bits([.options]), combo: .holdOptions), 2.0)
        XCTAssertNil(ControllerBridge.quitComboHoldTime(physical: bits([.options, .cross]), combo: .holdOptions))
        XCTAssertNil(ControllerBridge.quitComboHoldTime(physical: bits([.options, .share]), combo: .none))
        XCTAssertEqual(ControllerBridge.quitComboHoldTime(physical: bits([.l3, .r3]), combo: .l3r3), 0.5)
    }

    func testShareShortcutsAndCoinTap() {
        var st = ControllerBridge.ShortcutState()
        let t0 = Date()
        // SHARE + R1 → salva stato, nulla inoltrato al gioco
        var r = ControllerBridge.applyShortcuts(physical: PadButton.share.bit, state: &st, now: t0)
        XCTAssertEqual(r.forward, 0)
        r = ControllerBridge.applyShortcuts(physical: PadButton.share.bit | PadButton.r1.bit, state: &st, now: t0)
        XCTAssertEqual(r.commands, ["SAVE_STATE"])
        r = ControllerBridge.applyShortcuts(physical: PadButton.share.bit | PadButton.r1.bit, state: &st, now: t0)
        XCTAssertEqual(r.commands, [])          // solo sul fronte di pressione
        r = ControllerBridge.applyShortcuts(physical: 0, state: &st, now: t0)
        XCTAssertEqual(r.forward, 0)            // usato come scorciatoia: niente gettone
        // SHARE da solo → gettone al rilascio, per un attimo
        _ = ControllerBridge.applyShortcuts(physical: PadButton.share.bit, state: &st, now: t0)
        r = ControllerBridge.applyShortcuts(physical: 0, state: &st, now: t0)
        XCTAssertEqual(r.forward, PadButton.share.bit)
        r = ControllerBridge.applyShortcuts(physical: PadButton.cross.bit, state: &st, now: t0.addingTimeInterval(0.5))
        XCTAssertEqual(r.forward, PadButton.cross.bit)
    }

    func testShareThenOptionsGivesCoinAndStart() {
        var st = ControllerBridge.ShortcutState()
        let t0 = Date()
        _ = ControllerBridge.applyShortcuts(physical: PadButton.share.bit, state: &st, now: t0)
        _ = ControllerBridge.applyShortcuts(physical: PadButton.share.bit | PadButton.options.bit, state: &st, now: t0)
        var r = ControllerBridge.applyShortcuts(physical: PadButton.options.bit, state: &st, now: t0.addingTimeInterval(0.05))
        XCTAssertEqual(r.forward & PadButton.share.bit, PadButton.share.bit)    // gettone
        r = ControllerBridge.applyShortcuts(physical: 0, state: &st, now: t0.addingTimeInterval(0.3))
        XCTAssertEqual(r.forward, PadButton.options.bit)                         // poi START
        r = ControllerBridge.applyShortcuts(physical: 0, state: &st, now: t0.addingTimeInterval(0.5))
        XCTAssertEqual(r.forward, 0)
    }

    func testR3SavesAndL3LoadsByDefault() {
        let m = ButtonMapping.standard
        XCTAssertEqual(m.command(for: .r3), .saveState)
        XCTAssertEqual(m.command(for: .l3), .loadState)
        XCTAssertEqual(m.retroState(physical: PadButton.r3.bit), 0)   // non arriva al gioco
        var custom = m
        custom.assign(.saveState, to: .triangle)
        custom.assign(.x, to: .r3)
        let back = ButtonMapping(stored: custom.stored)
        XCTAssertEqual(back.command(for: .triangle), .saveState)
        XCTAssertNil(back.command(for: .r3))
        XCTAssertEqual(back.retroState(physical: PadButton.r3.bit), 1 << 9)
        // profilo salvato da una versione precedente (L3/R3 come tasti normali)
        let old = ButtonMapping(stored: ["l3": 14, "r3": 15])
        XCTAssertNil(old.command(for: .r3))
    }

    func testStandardMapping() {
        let m = ButtonMapping.standard
        let s = m.retroState(physical: PadButton.cross.bit | PadButton.share.bit | PadButton.left.bit)
        XCTAssertEqual(s, 1 << 0 | 1 << 2 | 1 << 6) // B, SELECT, LEFT
    }

    func testRemapAndDisable() {
        var m = ButtonMapping.standard
        m.assignments[.cross] = .some(.a)
        m.assignments[.circle] = .some(nil)
        XCTAssertEqual(m.retroState(physical: PadButton.cross.bit), 1 << 8)
        XCTAssertEqual(m.retroState(physical: PadButton.circle.bit), 0)
        let back = ButtonMapping(stored: m.stored)
        XCTAssertEqual(back.retroState(physical: PadButton.cross.bit), 1 << 8)
        XCTAssertEqual(back.retroState(physical: PadButton.circle.bit), 0)
    }

    func testProfileResolutionPrefersGameThenEmulator() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("profiles-\(UUID()).json")
        let store = ControllerProfiles(file: url)
        let game = Game(id: "arcade:sf2", title: "Street Fighter II", year: nil, manufacturer: nil, genre: .fighting, summary: "", emulator: .fbneo, status: .ok, romPath: nil, coverPath: nil)
        XCTAssertEqual(store.resolve(for: game).scope, .standard)
        store.set(.fighting6, for: .emulator(.fbneo))
        XCTAssertEqual(store.resolve(for: game).scope, .emulator(.fbneo))
        var custom = ButtonMapping.standard
        custom.assignments[.cross] = .some(.start)
        store.set(custom, for: .game(id: game.id, title: game.title))
        XCTAssertEqual(store.resolve(for: game).mapping.retroState(physical: PadButton.cross.bit), 1 << 3)
        store.remove(.game(id: game.id, title: game.title))
        XCTAssertEqual(ControllerProfiles(file: url).resolve(for: game).scope, .emulator(.fbneo))
    }
}

final class GameSettingsTests: XCTestCase {
    func testVolumeDecibels() {
        XCTAssertEqual(GameSettings.decibels(forPercent: 100), 0, accuracy: 0.001)
        XCTAssertEqual(GameSettings.decibels(forPercent: 50), -6.02, accuracy: 0.01)
        let muted = GameSettings.retroArchEntries(volume: 0, integer: false)
        XCTAssertEqual(muted["audio_mute_enable"], "true")
        XCTAssertEqual(muted["video_shader_enable"], "true")
    }

    func testShaderArguments() {
        let dir = URL(fileURLWithPath: "/x/shaders")
        XCTAssertEqual(GameSettings.launchArguments(shaderDirectory: dir, filter: .none), ["--set-shader", ""])
        XCTAssertEqual(GameSettings.launchArguments(shaderDirectory: dir, filter: .crtGeom),
                       ["--set-shader", "/x/shaders/shaders_glsl/crt/crt-geom.glslp"])
        XCTAssertEqual(GameSettings.retroArchEntries(volume: 100, integer: true)["video_shader_enable"], "true")
    }

    func testStateSlotsAndScreenshots() throws {
        XCTAssertEqual(SaveData.slot(fileName: "sf2.state", base: "sf2"), 0)
        XCTAssertEqual(SaveData.slot(fileName: "sf2.state12", base: "sf2"), 12)
        XCTAssertNil(SaveData.slot(fileName: "sf2.state.png", base: "sf2"))
        XCTAssertNil(SaveData.slot(fileName: "sf2.state.auto", base: "sf2"))
        XCTAssertNil(SaveData.slot(fileName: "sf2ce.state", base: "sf2"))

        let root = FileManager.default.temporaryDirectory.appendingPathComponent("savedata-\(UUID())")
        let core = root.appendingPathComponent("FinalBurn Neo")
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        for n in ["sf2.state", "sf2.state1", "sf2.state1.png", "sf2ce.state", "sf2-251205-101010.png", "other-1.png"] {
            try Data([1]).write(to: core.appendingPathComponent(n))
        }
        let game = Game(id: "arcade:sf2", title: "SF2", year: nil, manufacturer: nil, genre: .fighting, summary: "",
                        emulator: .fbneo, status: .ok, romPath: "/roms/sf2.zip", coverPath: nil)
        let states = SaveData.states(for: game, in: root)
        XCTAssertEqual(Set(states.map { $0.slot }), [0, 1])
        XCTAssertNotNil(states.first { $0.slot == 1 }?.thumbnail)
        XCTAssertEqual(SaveData.screenshots(for: game, in: root).count, 1)
    }

    func testPadCommandsBecomeRetroArchHotkeys() {
        let e = ControllerSettings.hotkeyEntries(mapping: .standard)
        XCTAssertEqual(e["input_save_state_btn"], "15")   // R3
        XCTAssertEqual(e["input_load_state_btn"], "14")   // L3
        XCTAssertEqual(e["input_screenshot_btn"], "nul")
        XCTAssertEqual(e["input_enable_hotkey_btn"], "nul")
        var m = ButtonMapping.standard
        m.assign(PadCommand.screenshot, to: .triangle)
        XCTAssertEqual(ControllerSettings.hotkeyEntries(mapping: m)["input_screenshot_btn"], "9")
    }

    func testHIDDualShockLayout() {
        XCTAssertEqual(HIDPadReader.button(forUsage: 2), .cross)
        XCTAssertEqual(HIDPadReader.button(forUsage: 12), .r3)
        XCTAssertEqual(HIDPadReader.button(forUsage: 9), .share)
        XCTAssertNil(HIDPadReader.button(forUsage: 13))   // PS: a parte
        XCTAssertEqual(HIDPadReader.hatBits(0), PadButton.up.bit)
        XCTAssertEqual(HIDPadReader.hatBits(3), PadButton.down.bit | PadButton.right.bit)
        XCTAssertEqual(HIDPadReader.hatBits(8), 0)
    }

    func testLeftStickActsAsDpadExceptN64() {
        XCTAssertEqual(ControllerSettings.analogEntries(for: .arcade)["input_player1_analog_dpad_mode"], "1")
        XCTAssertEqual(ControllerSettings.analogEntries(for: .snes)["input_player2_analog_dpad_mode"], "1")
        XCTAssertEqual(ControllerSettings.analogEntries(for: .n64)["input_player1_analog_dpad_mode"], "0")
    }

    func testN64RendererOptions() {
        XCTAssertEqual(GameSettings.n64CoreOptions(.gpu)["mupen64plus-rdp-plugin"], "gliden64")
        XCTAssertEqual(GameSettings.n64CoreOptions(.software)["mupen64plus-rsp-plugin"], "cxd4")
    }

    func testSmoothFilterAndPS1HD() throws {
        XCTAssertEqual(GameSettings.VideoFilter.smooth.presetPath, "arcade-station/morbido.glslp")
        XCTAssertTrue(GameSettings.presetText(stockShader: "/s/stock.glsl", smooth: true).contains("filter_linear0 = true"))
        XCTAssertEqual(GameSettings.effectiveFilter(for: .arcade, setting: .auto) == .crtEasymode
                       || GameSettings.filterOverride(for: .arcade) != nil, true)
        XCTAssertEqual(GameSettings.effectiveFilter(for: .ps1, setting: .scanlines), .scanlines)
        XCTAssertEqual(GameSettings.recommendedFilter(for: .n64), .smooth)
        XCTAssertEqual(GameSettings.nextFilter(after: .crtLottes), .none)
        XCTAssertEqual(GameSettings.nextFilter(after: .none), .smooth)
        XCTAssertEqual(GameSettings.swanstationCoreOptions(.hd3x)["swanstation_GPU_ResolutionScale"], "3")

        let sys = FileManager.default.temporaryDirectory.appendingPathComponent("ps1bios-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: sys, withIntermediateDirectories: true)
        XCTAssertFalse(PS1Bios.prepareForSwanStation(system: sys))
        try Data([1, 2, 3]).write(to: sys.appendingPathComponent("scph1001.bin"))
        XCTAssertTrue(PS1Bios.prepareForSwanStation(system: sys))
        for n in PS1Bios.swanstationNames {
            XCTAssertEqual(try Data(contentsOf: sys.appendingPathComponent(n)), Data([1, 2, 3]))
        }
    }
}
