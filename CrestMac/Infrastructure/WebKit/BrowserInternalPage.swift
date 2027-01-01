import SwiftUI
import WebKit

@MainActor
protocol BrowserPageSession {
    var core: CrestCore { get }
    var document: BrowserInternalPage.Document { get }

    func follow(owner: AnyObject, refresh: @escaping @MainActor () -> Void)
    func snapshot() throws -> Data
    func retire()
    func respond(
        to message: BrowserInternalPage.Message, data: Data, in view: NSView,
        reply: @escaping @MainActor (Data) -> Void
    ) throws
    func respond(to message: BrowserInternalPage.Message, data: Data) throws -> Data
}

extension BrowserPageSession {
    func retire() {}

    func respond(
        to message: BrowserInternalPage.Message, data: Data, in view: NSView,
        reply: @escaping @MainActor (Data) -> Void
    ) throws {
        reply(try respond(to: message, data: data))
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

extension WireReader {
    /// A page message must contain exactly one value of the expected kind.
    static func payload<Value>(_ data: Data, _ read: (inout WireReader) throws -> Value) throws -> Value {
        var reader = WireReader(Array(data))
        let value = try read(&reader)
        try reader.finish()
        return value
    }
}

extension WireWriter {
    func payload(appending answer: [UInt8]) -> Data {
        var result = Data(capacity: bytes.count + answer.count)
        result.append(contentsOf: bytes)
        result.append(contentsOf: answer)
        return result
    }
}

/// Bundled UI has a private world and no browser profile, external navigation or site scripts.
struct BrowserInternalPage: View {
    // MARK: - Types

    typealias Message = PageMessageName

    enum Document: Equatable {
        case settings(SettingsDestination)
        case spaceSettings(UUID, SettingsSpaceTab)
        case home, bring, spaces
        case review(ImportSource)
        case space(UUID, first: Bool)

        var kind: InternalPageKind {
            switch self {
            case .settings, .spaceSettings: .settings
            case .home: .home
            case .bring: .bring
            case .review: .review
            case .space: .space
            case .spaces: .spaces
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
            controller.addScriptMessageHandler(shell.bridge, contentWorld: .defaultClient, name: "crest")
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
            coordinator.bridge.retire()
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
                        source: script, injectionTime: .atDocumentEnd,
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
        private var scheduled = false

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
            retire()
            host = next
            generation += 1
            next.page.follow(owner: subscription) { [weak self, weak subscription] in
                if subscription != nil { self?.scheduleRefresh() }
            }
            refresh()
        }

        func retire() {
            subscription = NSObject()
            host?.page.retire()
            host = nil
            last = nil
            scheduled = false
        }

        private func scheduleRefresh() {
            guard !scheduled, view != nil else { return }
            scheduled = true
            Task { @MainActor [weak self, weak subscription] in
                guard let self, subscription != nil else { return }
                scheduled = false
                refresh()
            }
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
                        "page": host.page.document.kind.tag, "generation": generation,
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
                let body = message.body as? [Any], body.count == 3, body[0] as? Int == generation,
                let tag = body[1] as? Int, Message.all.indices.contains(tag),
                host.page.document.kind.messages.contains(Message.all[tag])
            else {
                replyHandler(nil, "Inactive page")
                return
            }
            let action = Message.all[tag]
            if action == .position, let offset = body[2] as? Double, offset.isFinite {
                host.scroll?.offset = max(0, offset)
                replyHandler(nil, nil)
                return
            }
            // Allow the editor's full UTF-8 limit plus the intent tag and length prefix.
            let limit =
                action == .edit && host.page.document == .settings(.adBlocking)
                ? (SetCustomFilters.maximumTextBytes + 12) / 3 * 4 : 131_072
            guard view.window != nil,
                !view.isHiddenOrHasHiddenAncestor,
                let text = body[2] as? String, text.utf8.count <= limit,
                let data = Data(base64Encoded: text)
            else {
                replyHandler(nil, "Unavailable page")
                return
            }
            do {
                try host.page.respond(to: action, data: data, in: view) { [weak subscription] reply in
                    guard subscription != nil else { return replyHandler(nil, "Inactive page") }
                    replyHandler(reply.base64EncodedString(), nil)
                }
            } catch {
                replyHandler(nil, "Invalid request")
            }
        }
    }
}
