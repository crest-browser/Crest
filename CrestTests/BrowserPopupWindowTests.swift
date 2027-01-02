import AppKit
import XCTest

@testable import Crest

@MainActor
final class BrowserPopupWindowTests: XCTestCase {
    // MARK: - Actions - Window ownership

    func testProviderPopupFromQuickWindowWithoutBrowserWindowHandlesItsOwnShortcuts() throws {
        let application = try BrowserMacApplication(opened: BrowserMacApplication.library().open())
        let windows = BrowserMacWindows(application: application, engineHost: WebKitShellHost.forTests)
        defer { windows.closeTransientWindowsWithoutAsking() }
        let space = try XCTUnwrap(application.browser.shownSpace)
        let url = try XCTUnwrap(URL(string: "about:blank"))
        let quickID = try XCTUnwrap(
            windows.openQuickWindow(
                BrowserQuickWindowRequest(url: url, spaceAssignment: BrowserSpaceRuntimeAssignment(space: space))))
        let quick = try XCTUnwrap(windows.quickWindow(quickID))
        let lease = try XCTUnwrap(application.pages.makeTransientPageLease(url: url, in: space))
        let present = try XCTUnwrap(application.pages.popupWindowPresenter)

        present(lease, url, quick.contentView)

        let popup = try XCTUnwrap(windows.window(for: lease.pageID))
        let actions = try XCTUnwrap(windows.pageActions(showing: popup))
        XCTAssertTrue(actions.commandPage === lease.page)
        XCTAssertFalse(actions.canPerform(.openLocation))
        XCTAssertTrue(actions.canPerform(.closeTabOrWindow))
        (popup as? BrowserMacWindow)?.closeAfterApproval()
        XCTAssertNil(lease.page)
        XCTAssertTrue(quick.isVisible)
    }

    func testDismissingPopupReleasesOnlyItsPageWithoutArchiving() throws {
        let application = try BrowserMacApplication(opened: BrowserMacApplication.library().open())
        let windows = BrowserMacWindows(application: application, engineHost: WebKitShellHost.forTests)
        let source = BrowserMacWindowRequest.normal(sourceWindowID: nil)
        windows.open(source, activation: .key)
        defer {
            windows.closeTransientWindowsWithoutAsking()
            (windows.window(for: source.id) as? BrowserMacWindow)?.closeAfterApproval()
        }
        let opener = try XCTUnwrap(application.windowCoordinator.existingModel(for: source.id))
        let space = try XCTUnwrap(opener.browser.shownSpace)
        let tabID = opener.browser.shownTab?.id
        let archived = space.archive.entries.map(\.tab.id)
        let url = try XCTUnwrap(URL(string: "https://provider.invalid/login"))
        let lease = try XCTUnwrap(opener.pages.makeTransientPageLease(url: url, in: space))
        windows.openPopupWindow(lease, url: url, pages: opener.pages, source: nil)
        let popup = try XCTUnwrap(windows.window(for: lease.pageID) as? BrowserMacWindow)
        XCTAssertNil(windows.quickWindow(lease.pageID))
        XCTAssertNotNil(lease.page)

        popup.closeAfterApproval()

        XCTAssertNil(lease.page)
        XCTAssertEqual(space.archive.entries.map(\.tab.id), archived)
        XCTAssertEqual(opener.browser.shownTab?.id, tabID)
        XCTAssertNotNil(windows.window(for: source.id))
    }
}
