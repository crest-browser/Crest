import AppKit
import Foundation
import WebKit

extension BrowserPage: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation?) {
        webKitEnginePage?.engine.navigationDidStart(navigation)
        invalidateFindDocument()
        translation.reset()
        linkHover?.beginNavigation()
        linkDrag?.beginNavigation()
        focusRestoration.invalidate()
        sitePermissionSession.resetMediaGrants()
        sitePermissionRequests.cancelAll()
        activeNavigation = navigation
        pictureInPicture?.invalidate()
        elementPicker.cancel()
        isAwaitingPopupNavigation = false
        beginBlockedPopupNavigation()
        beginGeolocationNavigation()
        beginHostedWebNotificationNavigation()
        // WebKit accepted the navigation Crest asked for, so the authorization
        // that came with it is spent.
        consumeAppInitiatedURL()
        pendingServerTrustIdentity = nil
        credentialState.didStartNavigation()
        readerModeSession?.invalidate()
        faviconSession?.invalidate()
        webKitAdapter?.reporter?.started(webView.url)
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation?) {
        guard isCurrentNavigation(navigation) else { return }
        invalidateFindDocument()
        if let reload = webKitAdapter?.webKitPage.engine.reloadAfterRestoreIfNeeded() {
            activeNavigation = reload
            return
        }
        mediaSessionCoordinator?.willCommitDocument()
        if let url = webView.url { webKitAdapter?.reporter?.committed(url) }
        zoomSession.committed(webView.url)
        externalSchemeCoordinator.pageCommitted(at: webView.url)
        linkHover?.didCommitNavigation()
        linkDrag?.didFinishNavigation()
        pictureInPicture?.navigationDidCommit()
        BrowserPictureInPicturePresenter.navigationDidCommit(in: self)
        committedNavigationCount += 1
        // A new document drops the supplements that described the old one; a
        // return to history keeps the entries the person may go forward to.
        let replacesStoppedHistory = webKitEnginePage?.engine.documentDidCommit(navigation) == true
        refreshNavigationState()
        if replacesStoppedHistory { navigationReporter?.reportHistory() }
        webKitAdapter?.webKitPage.resetAutomaticDownloads()
        Task { [weak self] in
            guard let self, let passkeyAccess = self.passkeyAccess,
                self.webKitView?.url?.webScheme?.isSecure == true,
                self.webKitView?.window?.isKeyWindow == true, NSApp.isActive
            else { return }
            await passkeyAccess.prepareForBrowsing()
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        if navigationAction.targetFrame?.isMainFrame == true {
            webKitAdapter?.webKitPage.engine.noteRestoredRequest(navigationAction.request)
        }
        navigationDecider.decision(
            for: navigationAction,
            isAppInitiated: isAppInitiated(navigationAction)
        ).apply(to: self, for: navigationAction, in: webView, decisionHandler: decisionHandler)
    }

    /// Where the pointer clicked the link `navigationAction` follows, for a
    /// link the person activated, which a Peek grows from.
    func linkSourcePresentation(
        for navigationAction: WKNavigationAction, in webView: WKWebView
    ) -> BrowserPeekSourcePresentation? {
        navigationAction.navigationType == .linkActivated
            ? peekSourcePresentation(for: navigationAction.request.url, in: webView) : nil
    }

    /// Opens a modified click's link in a new tab of the page's Space.
    func routeModifiedLink(_ request: URLRequest, selecting: Bool) {
        openModifiedLink(request, linkNavigationContext?.spaceID ?? spaceID, selecting)
    }

    private func peekSourcePresentation(
        for destinationURL: URL?,
        in webView: WKWebView
    ) -> BrowserPeekSourcePresentation? {
        guard let window = webView.window, let content = window.contentView else { return nil }
        let pointInWindow = window.convertPoint(fromScreen: NSEvent.mouseLocation)
        let pointInWebView = webView.convert(pointInWindow, from: nil)
        guard webView.bounds.contains(pointInWebView) else { return nil }

        return BrowserPeekSourcePresentation(
            touchPoint: content.convert(pointInWindow, from: nil),
            in: content.bounds.size,
            hasTopLeadingOrigin: content.isFlipped,
            label: destinationURL?.host ?? "Link"
        )
    }

    func downloadFeedbackSource(
        for destinationURL: URL?,
        in webView: WKWebView
    ) -> BrowserDownloadFeedbackSource? {
        guard
            let capture = downloadSourceStore.consume(
                destinationURL: destinationURL
            ),
            let window = webView.window,
            let contentView = window.contentView,
            webView.bounds.width > 0,
            webView.bounds.height > 0
        else { return nil }

        var pointInWebView = CGPoint(
            x: capture.normalizedTouchPoint.x * webView.bounds.width,
            y: capture.normalizedTouchPoint.y * webView.bounds.height
        )
        if !webView.isFlipped {
            pointInWebView.y = webView.bounds.height - pointInWebView.y
        }
        let pointInWindow = webView.convert(pointInWebView, to: nil)
        let pointInContent = contentView.convert(pointInWindow, from: nil)
        let pointFromTopLeading = CGPoint(
            x: pointInContent.x,
            y: contentView.isFlipped
                ? pointInContent.y
                : contentView.bounds.height - pointInContent.y
        )
        guard pointFromTopLeading.x.isFinite,
            pointFromTopLeading.y.isFinite
        else { return nil }
        return BrowserDownloadFeedbackSource(
            pointInGlobal: pointFromTopLeading,
            windowIdentifier: ObjectIdentifier(window)
        )
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void
    ) {
        if navigationResponse.isForMainFrame {
            webKitAdapter?.webKitPage.engine.noteRestoredResponse(navigationResponse.response)
        }
        decideResponsePolicy(for: navigationResponse, in: webView, decisionHandler: decisionHandler)
    }

    /// The Mac shows the download leaving the page once the core says it began.
    func prepareDownloadFeedback(_ source: BrowserDownloadFeedbackSource?, for _: WKDownload) {
        startedDownloadSource = source
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webKitEnginePage?.engine.clearHistoryTraversal()
        webKitAdapter?.webKitPage.engine.cancelPendingRestoreReload()
        faviconSession?.invalidate()
        invalidateFindDocument()
        translation.reset()
        readerModeSession?.invalidate()
        linkHover?.beginNavigation()
        linkDrag?.beginNavigation()
        focusRestoration.invalidate()
        pictureInPicture?.invalidate()
        credentialState.webContentProcessDidTerminate()
        httpAuthenticationSession.authenticationFailed()
        reportWebContentProcessStopped()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
        guard isCurrentNavigation(navigation) else { return }
        activeNavigation = nil
        let committedNavigation = committedNavigationCount
        Task { @MainActor [weak self, weak webView] in
            guard let self, let webView else { return }
            let documentTitle = try? await webView.evaluateJavaScript("document.title") as? String
            // A move within the document while its title was read, such as a
            // script router's first `replaceState`, belongs to this load,
            // which finishes where the document is now.
            guard self.activeNavigation == nil,
                self.committedNavigationCount == committedNavigation,
                let finishedURL = webView.url
            else { return }
            let title = documentTitle?.isEmpty == false ? documentTitle : webView.title
            self.completedNavigationCount += 1
            // The page keeps a clear under-page colour until its first load
            // finishes, so it follows the count once the count has moved.
            self.updateUnderPageBackground()
            self.webKitAdapter?.reporter?.finished(finishedURL, title: title)
        }
        mediaSessionCoordinator?.didFinishNavigation()
        refreshFavicon()
        Task { [weak self] in
            await self?.refreshReaderModeAvailability()
        }
        Task {
            await httpAuthenticationSession.authenticationSucceeded()
        }
    }

    func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation?,
        withError error: any Error
    ) {
        webKitAdapter?.webKitPage.engine.cancelPendingRestoreReload()
        if isCurrentNavigation(navigation) {
            linkHover?.didFailNavigation()
            linkDrag?.didFinishNavigation()
        }
        httpAuthenticationSession.authenticationFailed()
        recordNavigationFailure(
            error,
            replacedDocument: true,
            navigation: navigation
        )
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation?,
        withError error: any Error
    ) {
        webKitAdapter?.webKitPage.engine.cancelPendingRestoreReload()
        let isCurrent = isCurrentNavigation(navigation)
        if isCurrent {
            linkHover?.didFailNavigation()
            linkDrag?.didFinishNavigation()
        }
        httpAuthenticationSession.authenticationFailed()
        recordNavigationFailure(
            error,
            replacedDocument: false,
            navigation: navigation
        )
        if isCurrent { webKitEnginePage?.engine.provisionalNavigationFailed(navigation, error: error) }
    }
}
