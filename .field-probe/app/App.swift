import SwiftUI
import UIKit
import WebKit
import ObjectiveC

@main struct ProbeApp: App { var body: some Scene { WindowGroup { Holder().ignoresSafeArea() } } }
struct Holder: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Root { Root() }
    func updateUIViewController(_ r: Root, context: Context) {}
}
final class Root: UIViewController {
    var web: WKWebView!; let label = UILabel(); var peak = 0.0; var timer: Timer?
    static let script = """
    (() => { const key = /^\\s*(user-scalable)\\s*=/i;
      const fix = (m) => { const parts = (m.getAttribute('content') ?? '').split(/[,;]/).filter((p) => p.trim() && !key.test(p));
        const next = [...parts, 'user-scalable=no'].join(','); if (m.getAttribute('content') !== next) m.setAttribute('content', next); };
      const all = () => document.querySelectorAll('meta[name=viewport i]').forEach(fix);
      all(); new MutationObserver(all).observe(document, { childList: true, subtree: true, attributes: true, attributeFilter: ['content', 'name'] });
      document.addEventListener('DOMContentLoaded', () => { if (!document.querySelector('meta[name=viewport i]')) {
        const m = document.createElement('meta'); m.name = 'viewport'; m.content = 'user-scalable=no'; document.head.append(m); } });
    })();
    """
    override func viewDidLoad() {
        let env = ProcessInfo.processInfo.environment; let c = WKWebViewConfiguration()
        c.ignoresViewportScaleLimits = env["IGNORE"] == "1"
        if env["SCRIPT"] == "1" { c.userContentController.addUserScript(WKUserScript(source: Self.script, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .defaultClient)) }
        web = WKWebView(frame: view.bounds, configuration: c); web.autoresizingMask = [.flexibleWidth, .flexibleHeight]; view.addSubview(web)
        label.frame = CGRect(x: 0, y: 50, width: 400, height: 20); label.accessibilityIdentifier = "state"; view.addSubview(label)
        let vp = env["VP"] ?? ""
        let meta = vp.isEmpty ? "" : "<meta name=viewport content='\(vp)'>"
        web.loadHTMLString("<!doctype html><html><head>\(meta)</head><body style='font:13px system-ui'><p>Hello</p><p>x</p><p>x</p><p>x</p><input style='font-size:13px;width:150px;height:40px' placeholder=field><p>\(String(repeating: "Some words of text. ", count: 80))</p></body></html>", baseURL: URL(string: "https://example.com"))
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [self] _ in
            let s = web.scrollView; label.text = String(format: "z%.3f min%.3f max%.3f w%.0f", s.zoomScale, s.minimumZoomScale, s.maximumZoomScale, s.contentSize.width)
        }
        if env["DUMP"] == "1" {
            var out = ""
            for n in ["WKWebView", "WKContentView", "WKWebViewConfiguration", "WKPreferences", "WKScrollView", "WKWebpagePreferences"] {
                guard let cls = NSClassFromString(n) else { continue }; var k: UInt32 = 0
                let list = class_copyMethodList(cls, &k)!
                for i in 0..<Int(k) { let s = NSStringFromSelector(method_getName(list[i]))
                    if s.range(of: "calab|zoom|iewport|focusedElement|FocusRect", options: [.regularExpression, .caseInsensitive]) != nil { out += "\(n) \(s) \(String(cString: method_getTypeEncoding(list[i])!))\n" } }
            }
            try? out.write(toFile: "/tmp/field/dump.txt", atomically: true, encoding: .utf8)
            let f = (WKPreferences.self as AnyObject).perform(NSSelectorFromString("_features"))!.takeUnretainedValue() as! [NSObject]
            for x in f { let k = x.value(forKey: "key") as! String; if k.range(of: "zoom|scal|viewport|focus", options: [.regularExpression, .caseInsensitive]) != nil { out += "feature \(k)\n" } }
            try? out.write(toFile: "/tmp/field/dump.txt", atomically: true, encoding: .utf8)
        }
    }
}
