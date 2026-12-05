import XCTest
@testable import ArcadeStation

final class ControllerSettingsTests: XCTestCase {
    func testDefaultUsesGameControllerDriverAndOptionsShareQuit() {
        let e = ControllerSettings.retroArchEntries(driver: .mfi, quit: .optionsShare)
        XCTAssertEqual(e["input_joypad_driver"], "mfi")
        XCTAssertEqual(e["input_quit_gamepad_combo"], "4")   // INPUT_COMBO_START_SELECT
        XCTAssertEqual(e["input_menu_toggle_gamepad_combo"], "2") // L3 + R3
    }

    func testL3R3QuitDisablesMenuCombo() {
        let e = ControllerSettings.retroArchEntries(driver: .hid, quit: .l3r3)
        XCTAssertEqual(e["input_joypad_driver"], "hid")
        XCTAssertEqual(e["input_quit_gamepad_combo"], "2")
        XCTAssertEqual(e["input_menu_toggle_gamepad_combo"], "0")
    }
}
