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
