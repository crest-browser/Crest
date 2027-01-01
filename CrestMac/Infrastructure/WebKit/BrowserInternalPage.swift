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
struct BrowserInternalPage: View {
    // MARK: - Types

    enum Message: String {
        case edit, preview, position, check, request, surface
        case query, open, menu, add, scan, retry, choose, leave
    }

    enum Document: Equatable {
        case settings(SettingsDestination)
        case home, bring, spaces
        case review(ImportSource)
        case space(UUID, first: Bool)

        var name: String {
            switch self {
            case .settings: "settings"
            case .home: "home"
            case .bring: "bring"
            case .review: "review"
            case .space: "space"
            case .spaces: "spaces"
            }
        }

        var messages: [Message] {
            switch self {
            case .settings: [.edit, .preview, .query, .position, .surface, .open, .check, .request]
            default:
                [.edit, .check, .request, .query, .open, .menu, .add, .scan, .retry, .choose, .leave]
            }
        }
    }

    // MARK: - Variables

    let page: any BrowserPageSession
    var scroll: BrowserNativeScrollState?
    var preparation: Preparation?
    @State private var failed = false

    // MARK: - Actions - Hosting

    var body: some View {
        if failed {
            ContentUnavailableView {
                Label("This page couldn’t be opened", systemImage: "exclamationmark.triangle")
            } actions: {
                Button("Try Again") { failed = false }
                    .buttonStyle(.crestSecondary)
            }
            .onChange(of: page.document) { failed = false }
        } else {
            Renderer(host: self)
        }
    }

    /// Start an empty document during Settings layout or a deliberate sidebar hover.
    /// Only a mounted page gets a session and message handlers.
    @MainActor
    final class Preparation {
        private var pending: Shell?
        private var delay: Task<Void, Never>?

        func hover(_ over: Bool) {
            guard pending == nil else { return }
            delay?.cancel()
            guard over else { return }
            delay = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(65))
                guard !Task.isCancelled else { return }
                self?.start()
            }
        }

        func start() {
            guard pending == nil else { return }
            pending = Shell()
            delay = Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { self?.pending = nil }
            }
        }

        fileprivate func take() -> Shell? {
            delay?.cancel()
            defer { pending = nil }
            return pending
        }
    }

    private struct Renderer: NSViewRepresentable {
        let host: BrowserInternalPage

        func makeCoordinator() -> Shell { host.preparation?.take() ?? Shell() }

        func makeNSView(context: Context) -> WKWebView {
            let shell = context.coordinator
            let controller = shell.view.configuration.userContentController
            for message in host.page.document.messages {
                controller.addScriptMessageHandler(
                    shell.bridge, contentWorld: .defaultClient, name: message.rawValue)
            }
            return shell.view
        }

        func updateNSView(_ view: WKWebView, context: Context) {
            context.coordinator.bridge.show(host)
        }

        static func dismantleNSView(_ view: WKWebView, coordinator: Shell) {
            if let responder = view.window?.firstResponder as? NSView, responder.isDescendant(of: view) {
                view.window?.makeFirstResponder(nil)
            }
            if let input = NSTextInputContext.current, input.client as AnyObject === view { input.deactivate() }
            view.navigationDelegate = nil
            view.configuration.userContentController.removeAllScriptMessageHandlers()
            view.stopLoading()
            coordinator.bridge.view = nil
        }
    }

    @MainActor
    fileprivate struct Shell {
        let bridge = Coordinator()
        let view: WKWebView

        init() {
            let configuration = WKWebViewConfiguration()
            configuration.websiteDataStore = .nonPersistent()
            configuration.defaultWebpagePreferences.allowsContentJavaScript = false
            let controller = configuration.userContentController
            view = WKWebView(frame: .zero, configuration: configuration)
            view.navigationDelegate = bridge
            do {
                let bundle = Bundle(for: Coordinator.self)
                let language = bundle.preferredLocalizations.first ?? "en"
                let script = try Self.asset("js", in: bundle)
                let css = try Self.asset("css", in: bundle)
                controller.addUserScript(
                    WKUserScript(
                        source: script + "\nCrestPages.mount()", injectionTime: .atDocumentEnd,
                        forMainFrameOnly: true, in: .defaultClient))
                view.loadHTMLString(
                    """
                    <!doctype html><html lang="\(language)"><head><meta charset="utf-8">
                    <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src data:; base-uri 'none'; form-action 'none'">
                    <style>\(css)</style></head><body></body></html>
                    """, baseURL: nil)
            } catch {
                bridge.fail()
            }
        }

        private static func asset(_ type: String, in bundle: Bundle) throws -> String {
            guard let url = bundle.url(forResource: "CrestPages", withExtension: type, subdirectory: "CrestPages")
            else { throw CocoaError(.fileNoSuchFile) }
            return try String(contentsOf: url, encoding: .utf8)
        }

    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandlerWithReply, WKNavigationDelegate {
        // MARK: - Variables

        private var host: BrowserInternalPage?
        private var failed = false
        private var generation = 0
        private var subscription = NSObject()
        fileprivate weak var view: WKWebView?
        private var last: Data?

        // MARK: - Actions - Loading

        fileprivate func fail() {
            failed = true
            host?.failed = true
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy
        {
            action.targetFrame?.isMainFrame == true && action.request.url?.absoluteString == "about:blank"
                && view == nil
                ? .allow : .cancel
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.configuration.userContentController.removeAllUserScripts()
            view = webView
            refresh()
        }

        func webView(
            _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error
        ) {
            fail()
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { fail() }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            fail()
        }

        /// Reuse the renderer, retiring the previous subscription and any messages still in flight.
        func show(_ next: BrowserInternalPage) {
            guard host?.page.document != next.page.document else { return }
            if failed {
                Task { @MainActor in next.failed = true }
                return
            }
            host = next
            last = nil
            generation += 1
            subscription = NSObject()
            next.page.follow(owner: subscription) { [weak self, weak subscription] in
                if subscription != nil { self?.refresh() }
            }
            refresh()
        }

        private func refresh() {
            guard let view, let host else { return }
            do {
                let data = try host.page.snapshot()
                guard last != data else { return }
                last = data
                view.callAsyncJavaScript(
                    "CrestPages.render(page, generation, payload, top, id)",
                    arguments: [
                        "page": host.page.document.name, "generation": generation,
                        "payload": data.base64EncodedString(), "top": host.scroll?.offset ?? 0,
                        "id": UUID().uuidString.lowercased(),
                    ],
                    in: nil, in: .defaultClient
                ) { [weak self, weak subscription] result in
                    if subscription != nil, case .failure = result { self?.host?.failed = true }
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
            guard let view, let host, message.webView === view, message.frameInfo.isMainFrame,
                let body = message.body as? [Any], body.count == 2, body[0] as? Int == generation,
                let action = Message(rawValue: message.name)
            else {
                replyHandler(nil, "Inactive page")
                return
            }
            if action == .position, let offset = body[1] as? Double, offset.isFinite {
                host.scroll?.offset = max(0, offset)
                replyHandler(nil, nil)
                return
            }
            guard view.window != nil,
                !view.isHiddenOrHasHiddenAncestor,
                let text = body[1] as? String, text.utf8.count <= 131_072,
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
