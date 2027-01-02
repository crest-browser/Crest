import WebKit

// MARK: - Actions - WebKit

extension BrowserPageSubtitlesContentBridge {
    static let contentWorld = WKContentWorld.world(name: "com.pauldavis.crest.page-subtitles")

    /// Installs the bridge in every document `controller` serves, frames
    /// included, since a video embedded from another site floats from its
    /// own frame. A popup shares its opener's controller, so the lines go to
    /// the page that owns the web view they came from.
    static func install(in controller: WKUserContentController) {
        controller.add(
            BrowserScriptMessageProxy { message in
                guard let event = BrowserPageSubtitlesChanged(body: message.body) else { return }
                (message.webView as? BrowserDesktopWebView)?.menuHost?.receive(event)
            },
            contentWorld: contentWorld, name: messageHandlerName
        )
        controller.addUserScript(
            WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: false, in: contentWorld))
    }
}
