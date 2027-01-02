import AppKit
import Foundation
import WebKit

extension BrowserPage: WKUIDelegate {
    /// Only a wheel gesture WebKit leaves unused can take Crest's Back action.
    @objc(_webView:didNotHandleWheelEvent:)
    func webView(_ webView: WKWebView, didNotHandleWheelEvent event: NSEvent?) {
        guard let event, webView === self.webKitView else { return }
        (webView as? BrowserDesktopWebView)?.trackBackSwipe(event)
    }

    /// The PDF HUD supplies its live document bytes through this desktop
    /// callback, rather than creating a WKDownload. Keep the supplied data:
    /// fetching the URL again can lose edits or an authenticated response.
    @objc(_webView:saveDataToFile:suggestedFilename:mimeType:originatingURL:)
    func webView(
        _ webView: WKWebView,
        saveDataToFile data: Data,
        suggestedFilename: String,
        mimeType: String,
        originatingURL: URL
    ) {
        guard webView === self.webKitView else { return }
        let assignment = BrowserSpaceRuntimeAssignment(spaceID: spaceID, profileID: profileID)
        let feedbackSource = BrowserMacDownloadFeedbackSource.capture(in: webView)
        Task { [downloadCenter, spaceName] in
            await downloadCenter.saveData(
                data, suggestedFilename: suggestedFilename, mimeType: mimeType,
                originatingURL: originatingURL, assignment: assignment,
                spaceName: spaceName, feedbackSource: feedbackSource)
        }
    }

    /// WebKit's desktop presentation callback also covers entry from its own
    /// video context menu, including videos inside cross-origin frames.
    @objc(_webView:hasVideoInPictureInPictureDidChange:)
    func webView(_ webView: WKWebView, hasVideoInPictureInPictureDidChange isActive: Bool) {
        guard webView === webKitView else { return }
        if isActive, webKitEngine?.hasVideoInPictureInPicture != true {
            BrowserPictureInPicturePresenter.webKitEntered(from: self)
        }
        pictureInPicture?.nativePresentationDidChange(isActive: isActive)
        webKitEngine?.hasVideoInPictureInPicture = isActive
        refreshMediaActivity()
    }

    /// Native PiP's Restore action asks the embedder to reveal its document,
    /// and WebKit returns the video inline itself. The ordinary Close action
    /// does not send this callback. Fullscreen also uses it, so only a
    /// still-valid PiP source tells the core, which shows the page's tab.
    @objc(_webViewFullscreenMayReturnToInline:)
    func webViewFullscreenMayReturnToInline(_ webView: WKWebView) {
        guard webView === self.webKitView, pictureInPicture?.canRestoreSource == true else { return }
        corePage.report(PictureInPictureReturned(pageID: corePage.id))
    }

    /// Returns the popup's web view built from WebKit's own configuration, which
    /// is what keeps `window.open()` non-null, `window.opener` connected, and
    /// `about:blank` popups writable. The page offers the popup to the core,
    /// which decides where it shows, a Quick Window for one that asked for a
    /// window of its own and a tab beside this one otherwise, and keeps it on
    /// WebKit, this page's engine; Crest never loads that web view itself:
    /// WebKit drives the navigation it already scheduled. A popup the core
    /// refuses gets no window, and never a tab of its own.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        recordAcceptedPopup()
        let externalSchemeCoordinator = externalSchemeCoordinator
        let popups = BrowserPopupCoordinator(handOffExternalScheme: { destinationURL, trigger, origin in
            externalSchemeCoordinator.handOff(destinationURL: destinationURL, trigger: trigger, origin: origin)
        })
        let webKitPage = webKitAdapter?.webKitPage
        let foreground = corePage.selectsOpenedWindow(gesture: navigationAction.linkGesture)
        let popup = WebKitPopup(configuration: configuration, wantsWindow: windowFeatures.requestsPopupWindow)
        let request = navigationAction.request
        return popups.resolveOpen(for: navigationAction, currentURL: webView.url) { _ in
            webKitPage?.offer(popup, for: request, foreground: foreground)
        }
    }

    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable ([URL]?) -> Void
    ) {
        dialogPresenter.presentFileInput(
            options: BrowserFileInputOptions(
                allowsDirectories: parameters.allowsDirectories,
                allowsMultipleSelection: parameters.allowsMultipleSelection
            ),
            request: frame.request,
            completion: { [weak self] urls in
                guard let self, let urls else {
                    completionHandler(nil)
                    return
                }
                do {
                    try self.fileUploadAccess.prepare(urls)
                    completionHandler(urls)
                } catch {
                    self.dialogPresenter.presentFileAccessFailure(
                        error,
                        request: frame.request
                    ) { completionHandler(nil) }
                }
            }
        )
    }
}
