import XCTest
final class T: XCTestCase {
    @MainActor func testKeys() {
        for state in ["none", "field", "web", "webfield"] {
            let app = XCUIApplication(); app.launch(); sleep(4)
            if state == "field" { app.textFields["field"].tap() }
            if state == "web" { app.webViews.staticTexts["words"].tap() }
            if state == "webfield" { app.webViews.textFields.firstMatch.tap() }
            sleep(3); app.typeKey("z", modifierFlags: [.command, .shift]); sleep(3)
            for k in ["a", "b", "c", "e", "f", "g", "j", "m", "n", "o", "h", "d", "["] { app.typeKey(k, modifierFlags: [.command, .shift]); sleep(1) }
            for k in [XCUIKeyboardKey.leftArrow, .rightArrow, .upArrow] { app.typeKey(k, modifierFlags: .command); sleep(1) }
            sleep(1)
            if state == "web" { for k in ["m", "a", "h", "["] { app.typeKey(k, modifierFlags: [.command, .shift]); sleep(2) } }
            if state == "none" { app.buttons["Dump"].tap(); sleep(3) }
            print("KEYS \(state) \(app.staticTexts["log"].label)")
        }
    }
}
