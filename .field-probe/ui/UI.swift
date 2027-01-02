import XCTest
final class UI: XCTestCase {
    @MainActor func testAll() {
        var log = ""; func say(_ s: String) { log += s + "\n"; try? log.write(toFile: "/tmp/field/log-\(UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone").txt", atomically: true, encoding: .utf8) }
        let pages = ["width=device-width,initial-scale=1", "", "width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no"]
        var first = true
        for (ignore, script) in [("0", "0"), ("1", "0"), ("1", "1")] { for vp in pages {
            let app = XCUIApplication(); app.launchEnvironment = ["IGNORE": ignore, "SCRIPT": script, "VP": vp, "DUMP": first ? "1" : "0"]; first = false
            app.launch(); let st = app.staticTexts["state"]; let f = app.webViews.textFields.firstMatch
            guard f.waitForExistence(timeout: 20) else { say("no field"); continue }; sleep(1)
            let a = st.label; f.tap(); sleep(2); let b = st.label
            app.webViews.firstMatch.coordinate(withNormalizedOffset: .init(dx: 0.9, dy: 0.1)).tap(); sleep(1)
            app.webViews.firstMatch.pinch(withScale: 2, velocity: 2); sleep(1); let c = st.label
            say("ignore\(ignore) script\(script) [\(vp)]\n   before \(a)\n   field  \(b)\n   pinch  \(c)")
        } }
    }
}
