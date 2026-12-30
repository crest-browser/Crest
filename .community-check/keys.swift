// keys ctrltab <hold ms>: Control down, Tab tapped, Control released after the hold.
import CoreGraphics
import Foundation
let ms = UInt32(CommandLine.arguments[2])!
func key(_ code: CGKeyCode, _ down: Bool, _ flags: CGEventFlags) {
    let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down); e?.flags = flags; e?.post(tap: .cghidEventTap)
}
if CommandLine.arguments[1] != "ctrltab" { // double: Tab twice, 60 ms apart; close: Tab, then W after the wait. Control is held 900 ms more.
    let second: CGKeyCode = CommandLine.arguments[1] == "double" ? 48 : 13
    key(59, true, .maskControl); usleep(15000); key(48, true, .maskControl); usleep(15000); key(48, false, .maskControl)
    usleep(ms * 1000); key(second, true, .maskControl); usleep(15000); key(second, false, .maskControl); usleep(900000); key(59, false, []); exit(0)
}
key(59, true, .maskControl); usleep(15000); key(48, true, .maskControl); usleep(15000); key(48, false, .maskControl)
usleep(ms * 1000 - min(ms * 1000, 15000)); key(59, false, [])
