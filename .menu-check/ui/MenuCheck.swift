import XCTest

final class MenuCheck: XCTestCase {
    @MainActor func testSteps() throws {
        let env = ProcessInfo.processInfo.environment
        let out = URL(fileURLWithPath: env["OUT"]!)
        let app = XCUIApplication()
        var log = ""
        func say(_ t: String) { log += t + "\n"; try? log.write(to: out.appendingPathComponent("log.txt"), atomically: true, encoding: .utf8) }
        func find(_ n: String) -> XCUIElement {
            let q = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ OR label == %@", n, n))
            for e in q.allElementsBoundByIndex.reversed() where e.exists && e.isHittable { return e }
            return q.firstMatch
        }
        continueAfterFailure = true
        for step in env["STEPS"]!.split(separator: ";").map(String.init) {
            let parts = step.split(separator: "=", maxSplits: 1).map(String.init)
            let arg = parts.count > 1 ? parts[1] : ""
            switch parts[0] {
            case "launch":
                app.launchEnvironment = ["CREST_ISOLATED_SESSION": "1", "CREST_USE_IN_MEMORY_CREDENTIALS": "1"]
                for key in arg.split(separator: ",") { app.launchEnvironment[String(key)] = "1" }
                app.launch(); sleep(8)
            case "tap":
                let e = find(arg)
                guard e.waitForExistence(timeout: 5) else { say("MISSING \(arg)"); continue }
                e.isHittable ? e.tap() : e.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap(); sleep(2)
            case "rclick":
                let e = find(arg)
                guard e.waitForExistence(timeout: 5) else { say("MISSING \(arg)"); continue }
                guard XCUIDevice.shared.supportsPointerInteraction else { say("no pointer"); continue }
                e.rightClick(); sleep(3)
            case "press":
                let e = find(arg)
                guard e.waitForExistence(timeout: 5) else { say("MISSING \(arg)"); continue }
                e.press(forDuration: 1.3); sleep(2)
            case "hold":
                let c = arg.split(separator: ",").map(String.init)
                let q = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@", c[0]))
                for e in q.allElementsBoundByIndex { say("  at \(e.elementType.rawValue) \(e.label) \(e.frame)") }
                guard q.firstMatch.exists else { say("MISSING \(c[0])"); continue }
                q.firstMatch.coordinate(withNormalizedOffset: .init(dx: Double(c[1])!, dy: Double(c[2])!)).press(forDuration: 1.3); sleep(2)
            case "at":
                let c = arg.split(separator: ",").map { Double($0)! }
                app.coordinate(withNormalizedOffset: .init(dx: c[0], dy: c[1])).tap(); sleep(2)
            case "site": try? arg.write(toFile: "/tmp/menu/site", atomically: true, encoding: .utf8); sleep(1)
            case "command": app.typeKey(arg, modifierFlags: .command); sleep(2)
            case "home": XCUIDevice.shared.press(.home); sleep(5)
            case "key": app.typeKey(["return": XCUIKeyboardKey.return, "escape": .escape, "space": .space][arg]!, modifierFlags: []); sleep(2)
            case "commandshift": app.typeKey(arg, modifierFlags: [.command, .shift]); sleep(2)
            case "type": app.typeText(arg); sleep(1)
            case "wait": sleep(UInt32(arg)!)
            case "shot": try? XCUIScreen.main.screenshot().pngRepresentation.write(to: out.appendingPathComponent(arg + ".png"))
            case "until":
                let now = Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
                Thread.sleep(forTimeInterval: (Double(arg)! - now + 60).truncatingRemainder(dividingBy: 60))
            case "alerts":
                say("ALERTS \(arg): \(app.alerts.count)")
                for a in app.alerts.allElementsBoundByIndex {
                    say("  texts \(a.staticTexts.allElementsBoundByIndex.map(\.label))")
                    say("  buttons \(a.buttons.allElementsBoundByIndex.map(\.label)) fields \(a.textFields.count + a.secureTextFields.count)")
                }
            case "answer":
                let b = app.alerts.buttons[arg]
                guard b.waitForExistence(timeout: 4) else { say("MISSING answer \(arg)"); continue }
                b.tap(); sleep(2)
            case "menu":
                say("MENU \(arg)")
                for m in app.collectionViews.allElementsBoundByIndex {
                    for b in m.buttons.allElementsBoundByIndex { say("  [\(b.isEnabled ? "on " : "off")] \(b.label)") }
                }
            case "dump": try? app.debugDescription.write(to: out.appendingPathComponent(arg + ".txt"), atomically: true, encoding: .utf8)
            default: say("? \(step)")
            }
            say("did \(step)")
        }
    }
}
