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

    func testQuitCombos() {
        func bits(_ p: [ControllerBridge.Pad]) -> UInt16 { p.reduce(0) { $0 | 1 << UInt16($1.rawValue) } }
        XCTAssertEqual(ControllerBridge.quitComboHoldTime(state: bits([.start, .select]), combo: .optionsShare), 1.0)
        XCTAssertNil(ControllerBridge.quitComboHoldTime(state: bits([.start]), combo: .optionsShare))
        XCTAssertEqual(ControllerBridge.quitComboHoldTime(state: bits([.start]), combo: .holdOptions), 2.0)
        XCTAssertNil(ControllerBridge.quitComboHoldTime(state: bits([.start, .b]), combo: .holdOptions))
        XCTAssertNil(ControllerBridge.quitComboHoldTime(state: bits([.start, .select]), combo: .none))
        XCTAssertEqual(ControllerBridge.quitComboHoldTime(state: bits([.l3, .r3]), combo: .l3r3), 0.5)
    }
}
