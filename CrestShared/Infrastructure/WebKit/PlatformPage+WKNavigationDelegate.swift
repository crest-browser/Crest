import Foundation
import WebKit

/// The WebKit navigation callbacks the two Apple hosts receive alike.
extension BrowserPlatformPage {
    // MARK: - Actions - Navigation

    /// An old WebKit callback may arrive after the tab changed engines.
    func webView(
        _ webView: WKWebView,
        didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation?
    ) {
        guard isCurrentNavigation(navigation), webKitEnginePage != nil,
            let redirectedURL = webView.url
        else { return }
        navigationReporter?.redirected(to: redirectedURL)
    }

    func webView(
        _ webView: WKWebView,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler:
            @escaping @MainActor @Sendable (
                URLSession.AuthChallengeDisposition,
                URLCredential?
            ) -> Void
    ) {
        answerChallenge(challenge, completionHandler: completionHandler)
    }

    // MARK: - Actions - Downloads

    func webView(
        _ webView: WKWebView,
        navigationAction: WKNavigationAction,
        didBecome download: WKDownload
    ) {
        takeDownload(download, from: navigationAction.request.url, in: webView)
    }

    func webView(
        _ webView: WKWebView,
        navigationResponse: WKNavigationResponse,
        didBecome download: WKDownload
    ) {
        takeDownload(download, from: download.originalRequest?.url ?? navigationResponse.response.url, in: webView)
    }

    /// The person explicitly chose Download in a menu.
    func startRequestedDownload(_ download: WKDownload) {
        startDownload(download, isUserInitiated: true, feedbackSource: nil)
    }

    /// Only a trusted activation captured by the page can vouch for a
    /// download. A script can send a link activation too.
    private func takeDownload(_ download: WKDownload, from url: URL?, in webView: WKWebView) {
        let source = downloadFeedbackSource(for: url, in: webView)
        startDownload(download, isUserInitiated: source != nil, feedbackSource: source)
        discardDownloadOnlySurfaceIfNeeded()
    }

    private func startDownload(
        _ download: WKDownload, isUserInitiated: Bool, feedbackSource: BrowserDownloadFeedbackSource?
    ) {
        guard let webKitEnginePage else {
            download.cancel { _ in }
            return
        }
        prepareDownloadFeedback(feedbackSource, for: download)
        webKitEnginePage.startDownload(download, isUserInitiated: isUserInitiated)
    }
}
