import WebKit
import XCTest

@testable import Crest

/// The empty window a Quick Window's page opens and then points at a file, as
/// some sites' download buttons do.
@MainActor
final class WebKitDownloadWindowTests: XCTestCase {
    /// The file downloads as the Quick Window's own, asked for once. Anything
    /// else such a window heads to shows nowhere and leaves the Quick Window's
    /// page as it was, and a page has one such window at a time.
    func testOnlyADownloadComesOutOfAnEmptyWindowAQuickWindowOpens() async throws {
        let server = try BrowserPrivacyHTTPServer()
        try await server.start()
        defer { server.stop() }
        server.overrideResponse = { request in
            request.path == "/file"
                ? (
                    "200 OK",
                    "Content-Type: application/octet-stream\r\nContent-Disposition: attachment; filename=\"a.bin\"\r\n",
                    Data("file".utf8)
                )
                : ("200 OK", "Content-Type: text/html\r\n", Data("<!doctype html><p>Page</p>".utf8))
        }
        let (store, page, lease) = try quickWindow()
        defer { withExtendedLifetime(lease) {} }
        let start = server.url(host: "127.0.0.1", path: "/start")
        page.load(start)
        try await waitUntil("the Quick Window to load") { page.live.documentURL == start && !page.live.isLoading }
        let tabs = store.shownSpace?.tabs.models.map(\.id)

        // An ordinary page loads nowhere, and its window closes.
        try await run(
            "globalThis.shown = window.open(''); shown.location.href = '\(start.absoluteString)?shown';", in: page)
        try await waitUntil("the window of an ordinary page to close") {
            try await self.answer("return String(globalThis.shown.closed);", in: page) == "true"
        }
        XCTAssertEqual(page.live.documentURL, start)
        XCTAssertTrue(store.core.state.downloads.isEmpty)

        // The second window takes the first one's place, and its file downloads.
        let file = server.url(host: "127.0.0.1", path: "/file").absoluteString
        try await run(
            """
            const first = window.open(''), second = window.open('');
            first.location.href = '\(file)?first';
            second.location.href = '\(file)?second';
            """, in: page)
        try await waitUntil("the file to download") { store.core.state.downloads.count == 1 }
        XCTAssertEqual(server.requests.filter { $0.path == "/file" }.map(\.query), ["second"])
        XCTAssertEqual(page.live.documentURL, start)
        XCTAssertEqual(store.shownSpace?.tabs.models.map(\.id), tabs)
    }

    /// A window nothing loads in ends by itself.
    func testAnEmptyWindowEndsAtItsTimeLimit() async throws {
        let (_, page, lease) = try quickWindow()
        defer { withExtendedLifetime(lease) {} }
        let configuration = try XCTUnwrap(page.webView.configuration.copy() as? WKWebViewConfiguration)
        var ended = 0
        let window = WebKitDownloadWindow(
            WebKitPopup(configuration: configuration), from: try XCTUnwrap(page.webKitEnginePage),
            lifetime: .milliseconds(50)
        ) { _ in ended += 1 }
        try await waitUntil("the window to end") { ended == 1 }
        window.end()
        XCTAssertEqual(ended, 1)
    }

    // MARK: - Support

    private func quickWindow() throws -> (BrowserStore, BrowserPage, BrowserTransientPageLease) {
        let store = BrowserStore.hostingPages(.subSpaces)
        let pages = BrowserPagePool(browser: store, usesEphemeralWebsiteDataStores: true)
        let lease = try XCTUnwrap(
            pages.makeTransientPageLease(
                url: try XCTUnwrap(URL(string: "about:blank")), in: try XCTUnwrap(store.shownSpace)))
        return (store, try XCTUnwrap(lease.page), lease)
    }

    private func run(_ script: String, in page: BrowserPage) async throws {
        _ = try await page.webView.callAsyncJavaScript(script, contentWorld: .page)
    }

    private func answer(_ script: String, in page: BrowserPage) async throws -> String? {
        try await page.webView.callAsyncJavaScript(script, contentWorld: .page) as? String
    }
}
