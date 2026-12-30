import AppKit
import WebKit
setbuf(stdout, nil)
@MainActor final class Probe: NSObject, WKUIDelegate, WKNavigationDelegate, WKScriptMessageHandler {
    var asked = 0, fired = 0, policies: [String] = [], closed = false, policyDelay = 0.0
    @objc(_webView:runBeforeUnloadConfirmPanelWithMessage:initiatedByFrame:completionHandler:)
    func webView(_ w: WKWebView, ask m: String, frame: WKFrameInfo, done: @escaping (Bool) -> Void) { asked += 1; done(false) }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { fired += 1 }
    func webViewDidClose(_ w: WKWebView) { closed = true }
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        policies.append(a.request.url?.port.map(String.init) ?? "-"); decisionHandler(.allow)
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
@MainActor func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
@MainActor func run(_ name: String, swaps: Bool, touch: Bool, before: String? = nil, _ act: (WKWebView, (Double, Double) async -> Void) async -> Void) async {
    let c = WKWebViewConfiguration()
    c.websiteDataStore = .nonPersistent()
    if !swaps, let k = NSClassFromString("_WKProcessPoolConfiguration") as? NSObject.Type {
        let pc = k.init(); pc.setValue(false, forKey: "processSwapsOnNavigation")
        let alloc = (WKProcessPool.self as AnyObject).perform(NSSelectorFromString("alloc"))!.takeUnretainedValue()
        c.processPool = alloc.perform(NSSelectorFromString("_initWithConfiguration:"), with: pc)!.takeUnretainedValue() as! WKProcessPool
    }
    let p = Probe(); c.userContentController.add(p, name: "probe")
    let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 700, height: 500), styleMask: [.titled], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let w = WKWebView(frame: NSRect(x: 0, y: 0, width: 700, height: 500), configuration: c)
    w.uiDelegate = p; w.navigationDelegate = p; window.contentView = w
    window.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true); window.makeFirstResponder(w)
    if let before { w.load(URLRequest(url: URL(string: before)!)); await wait(1.5) }
    w.load(URLRequest(url: URL(string: "http://127.0.0.1:8810/leave")!)); await wait(1.5)
    let click: (Double, Double) async -> Void = { x, y in
        let at = NSPoint(x: x, y: 500 - y)
        for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(NSEvent.mouseEvent(with: t, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!); await wait(0.1)
        }
    }
    if touch {
        await click(100, 40); await wait(0.3)
        for t in [NSEvent.EventType.keyDown, .keyUp] { window.sendEvent(NSEvent.keyEvent(with: t, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, characters: "a", charactersIgnoringModifiers: "a", isARepeat: false, keyCode: 0)!); await wait(0.1) }
    }
    await wait(0.5)
    let typed = try? await w.evaluateJavaScript("document.querySelector('input').value")
    p.policies = []
    await act(w, click); await wait(2.5)
    let left = try? await w.evaluateJavaScript("document.querySelector('input')?.value ?? 'GONE'")
    print("PROBE \(name) swaps=\(swaps) touched=\(touch): typed=\(typed ?? "?") listener=\(p.fired) asked=\(p.asked) closed=\(p.closed) then text=\(left ?? "?") at \(w.url?.absoluteString ?? "-") policies=\(p.policies)")
    window.orderOut(nil); w.uiDelegate = nil
}
func go(_ s: String) -> URLRequest { URLRequest(url: URL(string: s)!) }
Task { @MainActor in
    let same = "http://127.0.0.1:8810/green", other = "http://localhost:8811/green"
    for swaps in [true, false] {
        await run("address same site", swaps: swaps, touch: true) { w, _ in w.load(go(same)) }
        await run("address other site", swaps: swaps, touch: true) { w, _ in w.load(go(other)) }
        await run("link same site", swaps: swaps, touch: true) { _, c in await c(100, 100) }
        await run("link other site", swaps: swaps, touch: true) { _, c in await c(100, 160) }
        await run("script other site", swaps: swaps, touch: true) { w, _ in _ = try? await w.evaluateJavaScript("location.href='\(other)';1") }
        await run("reload", swaps: swaps, touch: true) { w, _ in w.reload() }
        await run("back same site", swaps: swaps, touch: true, before: same) { w, _ in w.goBack() }
        await run("back other site", swaps: swaps, touch: true, before: other) { w, _ in w.goBack() }
        await run("close", swaps: swaps, touch: true) { w, _ in
            typealias T = @convention(c) (AnyObject, Selector) -> Bool; let s = NSSelectorFromString("_tryClose")
            print("tryClose", unsafeBitCast(w.method(for: s), to: T.self)(w, s)) }
        await run("address same site", swaps: swaps, touch: false) { w, _ in w.load(go(same)) }
        await run("address other site", swaps: swaps, touch: false) { w, _ in w.load(go(other)) }
    }
    exit(0)
}
app.run()
