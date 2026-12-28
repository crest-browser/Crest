import XCTest
final class T: XCTestCase {
    @MainActor func testKeys() {
        for state in ["web", "webfield", "field", "none"] {
            let app = XCUIApplication(); app.launch(); sleep(4)
            if state == "field" { app.textFields["field"].tap() }
            if state == "web" { app.webViews.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap() }
            if state == "webfield" { app.webViews.textFields.firstMatch.tap() }
            sleep(3); app.typeKey("z", modifierFlags: [.command, .shift]); sleep(3)
            for k in ["a", "b", "c", "e", "f", "g", "j", "m", "n", "o", "h", "d", "[", "p"] { app.typeKey(k, modifierFlags: [.command, .shift]); sleep(1) }
            for k in [XCUIKeyboardKey.leftArrow, .rightArrow, .upArrow] { app.typeKey(k, modifierFlags: .command); sleep(1) }
            sleep(1)
            if state == "web" { for k in ["m", "a", "h", "["] { app.typeKey(k, modifierFlags: [.command, .shift]); sleep(2) } }
            if state == "none" { app.buttons["Dump"].tap(); sleep(3) }
            app.typeKey("p", modifierFlags: [.command, .shift]); sleep(1)
            print("KEYS \(state) \(app.staticTexts["log"].label)")
            if state == "none" {
                app.swipeDown(); XCUIApplication(bundleIdentifier: "com.apple.springboard").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.001)).press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))); sleep(1)
                for m in ["File", "View"] { let b = app.menuBars.menuBarItems[m]; print("MENU \(m) \(b.exists)"); if b.exists { b.tap(); sleep(1); print("ITEMS \(m) " + app.menuItems.allElementsBoundByIndex.map(\.label).joined(separator: "|")); b.tap(); sleep(1) } }
            }
        }
    }
}
