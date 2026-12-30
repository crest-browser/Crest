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
            case "installed":
                // As the installed app starts, on a simulator made for this run.
                app.launchEnvironment = ["CREST_USE_IN_MEMORY_CREDENTIALS": "1"]
                app.launchArguments = ["-crest.onboarding.completed", "YES"]
                app.launch(); sleep(10)
            case "tap":
                let e = find(arg)
                guard e.waitForExistence(timeout: 5) else { say("MISSING \(arg)"); continue }
                e.isHittable ? e.tap() : e.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap(); sleep(2)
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
            case "key": app.typeKey(String(arg.last!), modifierFlags: arg.hasPrefix("shift-") ? [.command, .shift] : .command); sleep(3)
            case "disk", "outside":
                // The machine beside the simulator looks at the app's files, then answers.
                let ask = URL(fileURLWithPath: "/tmp/menu/ask"), answer = URL(fileURLWithPath: "/tmp/menu/answer")
                try? FileManager.default.removeItem(at: answer)
                try? arg.write(to: ask, atomically: true, encoding: .utf8)
                for _ in 0..<40 where !FileManager.default.fileExists(atPath: answer.path) { sleep(1) }
                if parts[0] == "outside" { app.activate(); sleep(3) }
                say("DISK \(arg)\n\((try? String(contentsOf: answer, encoding: .utf8)) ?? "no answer")")
            case "up": app.swipeUp(); sleep(1)
            case "home": XCUIDevice.shared.press(.home); sleep(4)
            case "end": app.terminate(); sleep(1)
            case "relaunch": app.launch(); sleep(8)
            case "swipe": arg == "right" ? app.swipeRight() : app.swipeLeft(); sleep(2)
            case "web":
                let file = URL(fileURLWithPath: "/tmp/menu/web.log")
                let texts = app.webViews.staticTexts.allElementsBoundByIndex.prefix(12).map(\.label).filter { $0.hasPrefix("Page") || $0.hasPrefix("Entries") || $0.hasPrefix("Kept") }
                say("SHOWS \(arg): \(texts) asked \(((try? String(contentsOf: file, encoding: .utf8)) ?? "?").split(separator: "\n").map { $0.dropFirst(6) })")
                try? Data().write(to: file)
            case "type":
                for _ in 0..<10 where app.keyboards.count == 0 { sleep(1) }
                if app.keyboards.count == 0 { say("NO KEYBOARD, tapping the field"); find("Command Palette").tap(); sleep(2) }
                app.typeText(arg); sleep(1)
            case "wait": sleep(UInt32(arg)!)
            case "shot": try? XCUIScreen.main.screenshot().pngRepresentation.write(to: out.appendingPathComponent(arg + ".png"))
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
