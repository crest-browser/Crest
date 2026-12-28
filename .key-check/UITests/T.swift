import XCTest
final class T: XCTestCase {
    @MainActor func testKeys() {
        for state in ["none", "field", "web", "webfield"] {
            let app = XCUIApplication(); app.launch(); sleep(4)
            if state == "field" { app.textFields["field"].tap() }
            if state == "web" { app.webViews.staticTexts["words"].tap() }
            if state == "webfield" { app.webViews.textFields.firstMatch.tap() }
            sleep(1)
            for k in ["a", "b", "c", "e", "f", "g", "j", "m", "n", "o", "h", "d", "["] { app.typeKey(k, modifierFlags: [.command, .shift]); usleep(250_000) }
            for k in [XCUIKeyboardKey.leftArrow, .rightArrow, .upArrow] { app.typeKey(k, modifierFlags: .command); usleep(250_000) }
            sleep(1)
            print("KEYS \(state) \(app.staticTexts["log"].label)")
        }
    }
}
