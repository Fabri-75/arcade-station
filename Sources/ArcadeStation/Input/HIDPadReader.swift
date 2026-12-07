import Foundation
import IOKit.hid

/// Lettura diretta del DualShock 4 con IOKit HID (disponibile su Catalina).
///
/// Su macOS 10.15 GameController.framework consegna i tasti solo all'app in primo piano: durante il gioco
/// è in primo piano RetroArch, quindi ARCADE STATION non riceverebbe nulla. IOKit HID invece funziona
/// anche in secondo piano (è lo stesso metodo che usa il driver "hid" di RetroArch) e non richiede
/// permessi speciali per i gamepad. Serve per le scorciatoie, la combinazione di uscita e la diagnostica.
final class HIDPadReader {
    static let shared = HIDPadReader()

    private struct DeviceState {
        var name: String
        var buttons: UInt16 = 0
        var hat: UInt16 = 0
        var stick: UInt16 = 0
        var ps = false
        var touch = false
        var physical: UInt16 { buttons | hat | stick }
    }

    private var manager: IOHIDManager?
    private var order: [Int] = []
    private var devices: [Int: DeviceState] = [:]
    /// Numero di eventi ricevuti (per la diagnostica).
    private(set) var eventsReceived = 0

    /// Stato fisico (bit di PadButton) dei pad collegati, nell'ordine di collegamento.
    var states: [UInt16] { order.compactMap { devices[$0]?.physical } }
    var psPressed: [Bool] { order.compactMap { devices[$0]?.ps } }
    /// Clic sul touchpad del DualShock 4 (usato per la pausa).
    var touchPressed: [Bool] { order.compactMap { devices[$0]?.touch } }
    var deviceNames: [String] { order.compactMap { devices[$0]?.name } }

    func start() {
        guard manager == nil else { return }
        let m = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matches: [[String: Any]] = [
            [kIOHIDDeviceUsagePageKey: kHIDPage_GenericDesktop, kIOHIDDeviceUsageKey: kHIDUsage_GD_GamePad],
            [kIOHIDDeviceUsagePageKey: kHIDPage_GenericDesktop, kIOHIDDeviceUsageKey: kHIDUsage_GD_Joystick],
        ]
        IOHIDManagerSetDeviceMatchingMultiple(m, matches as CFArray)
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(m, { ctx, _, _, device in
            guard let ctx = ctx else { return }
            Unmanaged<HIDPadReader>.fromOpaque(ctx).takeUnretainedValue().added(device)
        }, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(m, { ctx, _, _, device in
            guard let ctx = ctx else { return }
            Unmanaged<HIDPadReader>.fromOpaque(ctx).takeUnretainedValue().removed(device)
        }, ctx)
        IOHIDManagerRegisterInputValueCallback(m, { ctx, _, _, value in
            guard let ctx = ctx else { return }
            Unmanaged<HIDPadReader>.fromOpaque(ctx).takeUnretainedValue().received(value)
        }, ctx)
        IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let r = IOHIDManagerOpen(m, IOOptionBits(kIOHIDOptionsTypeNone))
        AppLog.write("Lettura diretta controller (IOKit HID): \(r == kIOReturnSuccess ? "attiva" : "errore \(r)")")
        manager = m
    }

    private static func key(_ device: IOHIDDevice) -> Int {
        Int(bitPattern: Unmanaged.passUnretained(device).toOpaque())
    }

    private func added(_ device: IOHIDDevice) {
        let k = HIDPadReader.key(device)
        guard devices[k] == nil else { return }
        let name = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? "gamepad"
        devices[k] = DeviceState(name: name)
        order.append(k)
        AppLog.write("Controller collegato (IOKit HID): \(name)")
    }

    private func removed(_ device: IOHIDDevice) {
        let k = HIDPadReader.key(device)
        devices[k] = nil
        order.removeAll { $0 == k }
    }

    /// Tasti del DualShock 4 secondo il suo descrittore HID (pagina Button, usage 1…14).
    static func button(forUsage usage: Int) -> PadButton? {
        switch usage {
        case 1: return .square
        case 2: return .cross
        case 3: return .circle
        case 4: return .triangle
        case 5: return .l1
        case 6: return .r1
        case 7: return .l2
        case 8: return .r2
        case 9: return .share
        case 10: return .options
        case 11: return .l3
        case 12: return .r3
        default: return nil
        }
    }

    /// Croce direzionale (hat switch): 0 = su, poi in senso orario; fuori intervallo = rilasciata.
    static func hatBits(_ value: Int) -> UInt16 {
        switch value {
        case 0: return PadButton.up.bit
        case 1: return PadButton.up.bit | PadButton.right.bit
        case 2: return PadButton.right.bit
        case 3: return PadButton.down.bit | PadButton.right.bit
        case 4: return PadButton.down.bit
        case 5: return PadButton.down.bit | PadButton.left.bit
        case 6: return PadButton.left.bit
        case 7: return PadButton.up.bit | PadButton.left.bit
        default: return 0
        }
    }

    private func received(_ value: IOHIDValue) {
        let element = IOHIDValueGetElement(value)
        let k = HIDPadReader.key(IOHIDElementGetDevice(element))
        guard var st = devices[k] else { return }
        let page = Int(IOHIDElementGetUsagePage(element))
        let usage = Int(IOHIDElementGetUsage(element))
        let v = IOHIDValueGetIntegerValue(value)
        eventsReceived += 1
        if page == kHIDPage_Button {
            if usage == 13 {
                st.ps = v != 0
            } else if usage == 14 {
                st.touch = v != 0
            } else if let b = HIDPadReader.button(forUsage: usage) {
                if v != 0 { st.buttons |= b.bit } else { st.buttons &= ~b.bit }
            }
        } else if page == kHIDPage_GenericDesktop {
            let lo = IOHIDElementGetLogicalMin(element), hi = IOHIDElementGetLogicalMax(element)
            if usage == kHIDUsage_GD_Hatswitch {
                st.hat = v < lo || v > hi ? 0 : HIDPadReader.hatBits(v - lo)
            } else if usage == kHIDUsage_GD_X || usage == kHIDUsage_GD_Y, hi > lo {
                let n = Double(v - lo) / Double(hi - lo) * 2 - 1   // -1 … 1
                let (minus, plus): (PadButton, PadButton) = usage == kHIDUsage_GD_X ? (.left, .right) : (.up, .down)
                st.stick &= ~(minus.bit | plus.bit)
                if n < -0.5 { st.stick |= minus.bit } else if n > 0.5 { st.stick |= plus.bit }
            }
        }
        devices[k] = st
    }
}
