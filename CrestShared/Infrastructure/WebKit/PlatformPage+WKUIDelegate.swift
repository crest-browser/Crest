import WebKit

/// The questions and close requests WebKit sends to the page on both Apple
/// platforms. Each host supplies its own upload, popup and menu callbacks.
extension BrowserPlatformPage {
    // MARK: - Actions - Leaving a document

    /// WebKit asks a page's beforeunload question only through this SPI.
    /// A prepared close and an ordinary navigation ask the same question.
    @objc(_webView:runBeforeUnloadConfirmPanelWithMessage:initiatedByFrame:completionHandler:)
    func webView(
        _ webView: WKWebView,
        runBeforeUnloadConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (Bool) -> Void
    ) {
        let engine = webKitEngine
        if engine?.hasAgreedToLeave == true { return completionHandler(true) }
        engine?.beforeUnloadPanelWillAppear()
        askScriptDialog(.beforeUnload, message: message, defaultText: nil, frame: frame) { [weak self] leaving, _ in
            completionHandler(leaving)
            engine?.beforeUnloadPanelDidFinish(leaving: leaving)
            if !leaving { self?.navigationReporter?.stayed() }
        }
    }

    /// A close Crest prepared reports its approval here. Otherwise ask
    /// the core whether the page can close its window with `window.close()`.
    func webViewDidClose(_ webView: WKWebView) {
        if webKitEngine?.webViewDidClose() == true { return }
        corePage.report(PageCloseRequested(pageID: corePage.id))
    }

    // MARK: - Actions - Script dialogs

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable () -> Void
    ) {
        askScriptDialog(.alert, message: message, defaultText: nil, frame: frame) { _, _ in completionHandler() }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (Bool) -> Void
    ) {
        askScriptDialog(.confirm, message: message, defaultText: nil, frame: frame) { accepted, _ in
            completionHandler(accepted)
        }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (String?) -> Void
    ) {
        askScriptDialog(.prompt, message: prompt, defaultText: defaultText, frame: frame) { accepted, text in
            completionHandler(accepted ? text ?? "" : nil)
        }
    }

    // MARK: - Actions - Permissions

    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void
    ) {
        answerMediaCapture(type, origin: origin, in: webView, decisionHandler: decisionHandler)
    }

    @available(macOS 27.0, iOS 27.0, *)
    func webView(
        _ webView: WKWebView,
        requestGeolocationPermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void
    ) {
        answerLocation(origin: origin, frame: frame, in: webView, decisionHandler: decisionHandler)
    }
}
