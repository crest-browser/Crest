import SwiftUI
import WebKit

@MainActor
protocol BrowserPageSession {
    var core: CrestCore { get }
    var document: BrowserInternalPage.Document { get }

    func follow(owner: AnyObject, refresh: @escaping @MainActor () -> Void)
    func snapshot() throws -> Data
    func respond(to message: BrowserInternalPage.Message, data: Data) throws -> Data
}

extension BrowserPageSession {
    func decode(_ data: Data) throws -> any Intent {
        var reader = WireReader(Array(data))
        let intent = try CoreCodec.decodeIntent(from: &reader)
        try reader.finish()
        return intent
    }

    func send(_ intent: any Intent) -> Data {
        do throws(Rejection) {
            try core.send(intent)
            return Data()
        } catch {
            var writer = WireWriter()
            error.encode(into: &writer)
            return Data(writer.bytes)
        }
    }
}

/// Bundled UI has a private world and no browser profile, external navigation or site scripts.
struct BrowserInternalPage: NSViewRepresentable {
    // MARK: - Types

    enum Message: String {
        case edit, preview, position, check, request
    }

    enum Document: String {
        case search, home

        var messages: [Message] {
            switch self {
            case .search: [.edit, .preview, .position]
            case .home: [.edit, .check, .request]
            }
        }
    }

    struct Assets {
        let script: URL
        let style: URL
    }

    // MARK: - Static Variables

    static let assets: Assets? = {
        let bundle = Bundle(for: Coordinator.self)
        guard bundle.preferredLocalizations.first?.hasPrefix("en") == true,
            let script = bundle.url(forResource: "CrestPages", withExtension: "js", subdirectory: "CrestPages"),
            let style = bundle.url(forResource: "CrestPages", withExtension: "css", subdirectory: "CrestPages")
        else { return nil }
        return Assets(script: script, style: style)
    }()

    // MARK: - Variables

    let assets: Assets
    let page: any BrowserPageSession
    var scroll: BrowserNativeScrollState?
    @Binding var failed: Bool

    // MARK: - Actions - Hosting

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let controller = configuration.userContentController
        for message in page.document.messages {
            controller.addScriptMessageHandler(
                context.coordinator, contentWorld: .defaultClient, name: message.rawValue)
        }
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        do {
            let script = try String(contentsOf: assets.script, encoding: .utf8)
            let css = try String(contentsOf: assets.style, encoding: .utf8)
            controller.addUserScript(
                WKUserScript(
                    source: script + "\nCrestPages.mount('\(page.document.rawValue)')", injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true,
                    in: .defaultClient))
            view.loadHTMLString(
                """
                <!doctype html><html><head><meta charset="utf-8">
                <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src data:; base-uri 'none'; form-action 'none'">
                <style>\(css)</style></head><body></body></html>
                """, baseURL: nil)
        } catch {
            Task { @MainActor in failed = true }
        }
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {}

    static func dismantleNSView(_ view: WKWebView, coordinator: Coordinator) {
        view.navigationDelegate = nil
        view.configuration.userContentController.removeAllScriptMessageHandlers()
        view.stopLoading()
        coordinator.view = nil
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandlerWithReply, WKNavigationDelegate {
        // MARK: - Variables

        private let host: BrowserInternalPage
        fileprivate weak var view: WKWebView?
        private var last: Data?

        // MARK: - Initializers

        init(_ host: BrowserInternalPage) {
            self.host = host
        }

        // MARK: - Actions - Loading

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy
        {
            action.targetFrame?.isMainFrame == true && action.request.url?.absoluteString == "about:blank"
                && view == nil
                ? .allow : .cancel
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            view = webView
            host.page.follow(owner: self) { [weak self] in self?.refresh() }
            refresh()
        }

        func webView(
            _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error
        ) {
            host.failed = true
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { host.failed = true }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            host.failed = true
        }

        private func refresh() {
            guard let view else { return }
            do {
                let data = try host.page.snapshot()
                guard last != data else { return }
                last = data
                view.callAsyncJavaScript(
                    "window.renderPage(payload, top, id)",
                    arguments: [
                        "payload": data.base64EncodedString(), "top": host.scroll?.offset ?? 0,
                        "id": UUID().uuidString.lowercased(),
                    ],
                    in: nil, in: .defaultClient
                ) { [weak self] result in
                    if case .failure = result { self?.host.failed = true }
                }
            } catch {
                host.failed = true
            }
        }

        // MARK: - Actions - Messages

        func userContentController(
            _ controller: WKUserContentController, didReceive message: WKScriptMessage,
            replyHandler: @escaping @MainActor (Any?, String?) -> Void
        ) {
            guard let view, message.webView === view, message.frameInfo.isMainFrame,
                let action = Message(rawValue: message.name)
            else {
                replyHandler(nil, "Inactive page")
                return
            }
            if action == .position, let offset = message.body as? Double, offset.isFinite {
                host.scroll?.offset = max(0, offset)
                replyHandler(nil, nil)
                return
            }
            guard view.window != nil,
                !view.isHiddenOrHasHiddenAncestor,
                let text = message.body as? String, text.utf8.count <= 131_072,
                let data = Data(base64Encoded: text)
            else {
                replyHandler(nil, "Unavailable page")
                return
            }
            do {
                let reply = try host.page.respond(to: action, data: data)
                replyHandler(reply.base64EncodedString(), nil)
            } catch {
                replyHandler(nil, "Invalid request")
            }
        }
    }
}
