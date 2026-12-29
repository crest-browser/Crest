import XCTest

final class CopyCheck: XCTestCase {
    @MainActor func testSteps() throws {
        let env = ProcessInfo.processInfo.environment
        let out = URL(fileURLWithPath: env["OUT"]!)
        let app = XCUIApplication()
        var log = ""
        func say(_ t: String) {
            log += String(format: "%.1f ", Date().timeIntervalSince1970) + t + "\n"
            try? log.write(to: out.appendingPathComponent("log.txt"), atomically: true, encoding: .utf8)
        }
        continueAfterFailure = true
        for step in env["STEPS"]!.split(separator: ";").map(String.init) {
            let parts = step.split(separator: "=", maxSplits: 1).map(String.init), arg = parts.count > 1 ? parts[1] : ""
            switch parts[0] {
            case "launch":
                app.launchEnvironment = ["CREST_USE_IN_MEMORY_CREDENTIALS": "1", "CREST_ISOLATED_SESSION": "1", "CREST_ISOLATED_PERSISTENCE_ID": "copy"]
                if let cap = env["CAP"], !cap.isEmpty { app.launchEnvironment["DOTNET_GCHeapHardLimit"] = cap }
                app.launchArguments = ["-crest.onboarding.completed", "YES"]
                app.launch()
            case "keyboard": _ = app.keyboards.firstMatch.waitForExistence(timeout: 6); say("keyboard \(app.keyboards.count)")
            case "dismiss": app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.35)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.8)))
            case "tabs":
                let tabs = app.descendants(matching: .any)["tab-viewer-button"].firstMatch
                say("button \(tabs.waitForExistence(timeout: 5))"); tabs.tap()
            case "type": app.typeText(arg + "\n")
            case "wait": Thread.sleep(forTimeInterval: Double(arg)!)
            case "shot": try? XCUIScreen.main.screenshot().pngRepresentation.write(to: out.appendingPathComponent(arg + ".png"))
            default: say("? \(step)")
            }
            say("did \(step), state \(app.state.rawValue)")
        }
    }
}
