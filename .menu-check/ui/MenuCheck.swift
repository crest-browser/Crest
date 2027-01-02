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
                for key in arg.split(separator: ",") { let p = key.split(separator: ":").map(String.init); app.launchEnvironment[p[0]] = p.count > 1 ? p[1] : "1" }
                app.launch(); sleep(8)
            case "tap":
                let e = find(arg)
                guard e.waitForExistence(timeout: 5) else { say("MISSING \(arg)"); continue }
                e.isHittable ? e.tap() : e.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap(); sleep(2)
            case "scale":
                let t = app.webViews.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'scale'")).firstMatch
                say("  \(arg): \(t.waitForExistence(timeout: 8) ? t.label : "NO SCALE")")
            case "field":
                let f = app.webViews.textFields.firstMatch
                guard f.waitForExistence(timeout: 8) else { say("MISSING field"); continue }
                f.tap(); sleep(2); say("  keyboard \(app.keyboards.firstMatch.exists) field \(f.frame)")
            case "blur":
                app.webViews.firstMatch.coordinate(withNormalizedOffset: .init(dx: 0.9, dy: 0.12)).tap(); sleep(1)
            case "pinch": app.webViews.firstMatch.pinch(withScale: Double(arg)!, velocity: Double(arg)! > 1 ? 2 : -2); sleep(2)
            case "reach":
                let e = app.descendants(matching: .any).matching(identifier: arg).firstMatch
                for _ in 0..<8 where !(e.exists && e.isHittable) { app.swipeUp(velocity: .slow); sleep(1) }
                say("  \(arg) exists \(e.exists) value \(e.exists ? "\(e.value ?? "")" : "-") \(e.exists ? "\(e.frame)" : "")")
            case "flip":
                let e = app.switches.matching(identifier: arg).firstMatch
                guard e.exists else { say("MISSING \(arg)"); continue }
                let knob = e.switches.firstMatch; (knob.exists ? knob : e).coordinate(withNormalizedOffset: .init(dx: knob.exists ? 0.5 : 0.92, dy: 0.5)).tap(); sleep(1); say("  now \(e.value ?? "")")
            case "write":
                let area = app.webViews.textViews.firstMatch
                guard area.waitForExistence(timeout: 8) else { say("MISSING text area"); continue }
                area.coordinate(withNormalizedOffset: .init(dx: 0.4, dy: 0.3)).tap(); sleep(2); area.typeText(arg); sleep(1); say("  holds \(area.value ?? "")")
            case "open":
                let item = app.buttons["Move to Space"]
                for attempt in 1...4 where !item.exists {
                    let q = app.buttons.matching(NSPredicate(format: "label == %@", arg)).allElementsBoundByIndex.filter { $0.isHittable && $0.frame.height < 90 }
                    guard let row = q.min(by: { $0.frame.minX < $1.frame.minX }) else { say("  no row, attempt \(attempt)"); sleep(1); continue }
                    if UIDevice.current.userInterfaceIdiom == .pad, attempt % 2 == 1 { row.rightClick() } else { row.press(forDuration: 1.3) }
                    _ = item.waitForExistence(timeout: 4)
                    say("  attempt \(attempt) at \(row.frame) menu \(item.exists)")
                }
                if !item.exists { say("MISSING menu") }
            case "choose":
                sleep(1)
                let q = app.buttons.matching(NSPredicate(format: "label == %@", arg)).allElementsBoundByIndex
                for e in q { say("  \(arg) at \(e.frame) = \(e.value ?? "") hittable \(e.isHittable)") }
                guard let e = q.last(where: { !"\($0.value ?? "")".contains("Open Space") && $0.exists }) else { say("MISSING \(arg)"); continue }
                e.isHittable ? e.tap() : e.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap(); sleep(3)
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
            case "film": try? arg.write(toFile: "/tmp/menu/film", atomically: true, encoding: .utf8); sleep(3)
            case "card":
                let q = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", arg)).allElementsBoundByIndex.filter { $0.frame.width > 60 && $0.frame.minY > 80 }
                for e in q { say("  card \(e.elementType.rawValue) \(e.identifier) \(e.label) \(e.frame) \(e.isHittable)") }
                guard let e = q.last else { say("MISSING card \(arg)"); continue }
                e.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.5)).tap(); sleep(1)
            case "narrow":
                let from = app.coordinate(withNormalizedOffset: .init(dx: 0.988, dy: 0.99)), to = app.coordinate(withNormalizedOffset: .init(dx: 0.45, dy: 0.97))
                from.press(forDuration: 0.3, thenDragTo: to); sleep(4); say("  window \(app.frame)")
            case "home": XCUIDevice.shared.press(.home); sleep(5)
            case "key": app.typeKey(["return": XCUIKeyboardKey.return, "escape": .escape, "space": .space][arg]!, modifierFlags: []); sleep(2)
            case "commandshift": app.typeKey(arg, modifierFlags: [.command, .shift]); sleep(2)
            case "type": app.typeText(arg); sleep(1)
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
