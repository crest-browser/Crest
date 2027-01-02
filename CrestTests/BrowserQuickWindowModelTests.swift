import AppKit
import Observation
import WebKit
import XCTest

@testable import Crest

@MainActor
final class BrowserQuickWindowModelTests: XCTestCase {
    func testWindowTitleFollowsOnlyItsLeaseAndRedactsOnLock() async throws {
        let context = try makeContext(workspaceKind: .persistent)
        context.model.preparePage(isActive: true)
        let page = try XCTUnwrap(context.model.page)
        page.webView.loadHTMLString("<title>Quick page</title>", baseURL: context.model.request.url)
        try await waitUntil { page.live.title == "Quick page" && !page.live.isLoading }
        XCTAssertEqual(context.model.title, "Quick page")
        let selected = try XCTUnwrap(context.browser.shownTab)
        XCTAssertTrue(
            context.browser.setTabCustomTitle(
                "Unrelated selected tab", for: selected.id,
                matching: BrowserSpaceRuntimeAssignment(space: context.source)))
        XCTAssertEqual(context.model.title, "Quick page")
        let changed = expectation(description: "Quick Window observes document title")
        withObservationTracking {
            _ = context.model.title
        } onChange: {
            changed.fulfill()
        }
        try await page.webView.evaluateJavaScript("document.title = 'Updated quick page'")
        await fulfillment(of: [changed], timeout: 2)
        XCTAssertEqual(context.model.title, "Updated quick page")
        XCTAssertNil(context.browser.updateSpaceAccessPolicy(.deviceOwnerAuthentication, in: context.source.id))
        XCTAssertEqual(
            context.model.title, String(localized: "Quick Window"))
    }

    func testRelockedSourceRejectsLatePromotionAndRestore() throws {
        let context = try makeContext(workspaceKind: .persistent)
        context.model.preparePage(isActive: true)
        let lease = try XCTUnwrap(context.model.window.lease)
        XCTAssertNil(context.browser.updateSpaceAccessPolicy(.deviceOwnerAuthentication, in: context.source.id))

        XCTAssertFalse(context.model.promote(to: BrowserSpaceRuntimeAssignment(space: context.destination)))
        XCTAssertEqual(
            context.browser.spaceModel(context.destination.id)?.tabs.models.count,
            context.destination.tabs.count
        )

        let rejectedURL = try XCTUnwrap(
            URL(string: "https://locked-source.crest.test/rejected")
        )
        XCTAssertFalse(context.model.open(rejectedURL, isActive: true))
        XCTAssertEqual(context.model.window.url, context.model.request.url)
        XCTAssertTrue(context.model.window.lease === lease)

        lease.releaseForMemoryPressure()
        context.model.window.restorePage()
        XCTAssertNil(lease.page)
        XCTAssertNil(context.model.window.lease)
        context.model.preparePage(isActive: true)
        XCTAssertNil(context.model.window.lease)
        XCTAssertEqual(context.model.window.url, context.model.request.url)
        XCTAssertTrue(context.model.window.isOpen)
    }

    func testPromotionKeepsTheTabInTheWindowAlreadyShowingItsSpace() async throws {
        let application = try BrowserMacApplication(opened: BrowserMacApplication.library().open())
        let windows = BrowserMacWindows(application: application, engineHost: WebKitShellHost.forTests)
        let sourceRequest = BrowserMacWindowRequest.normal(sourceWindowID: nil)
        let targetRequest = BrowserMacWindowRequest.normal(sourceWindowID: sourceRequest.id)
        defer {
            windows.closeTransientWindowsWithoutAsking()
            (windows.window(for: targetRequest.id) as? BrowserMacWindow)?.closeAfterApproval()
            (windows.window(for: sourceRequest.id) as? BrowserMacWindow)?.closeAfterApproval()
        }
        windows.open(sourceRequest, activation: .key)
        windows.open(targetRequest, activation: .key)
        let source = try XCTUnwrap(application.windowCoordinator.existingModel(for: sourceRequest.id)?.browser)
        let target = try XCTUnwrap(application.windowCoordinator.existingModel(for: targetRequest.id)?.browser)
        let sourceSpace = try XCTUnwrap(source.shownSpace)
        let sourceTabID = source.shownTab?.id
        try target.addSpace()
        let targetSpace = try XCTUnwrap(target.shownSpace)
        let targetTabID = target.shownTab?.id
        XCTAssertNotEqual(sourceSpace.id, targetSpace.id)
        try await waitUntil {
            application.stackedWindowIDs.contains(sourceRequest.id)
                && application.stackedWindowIDs.contains(targetRequest.id)
        }

        let url = try XCTUnwrap(URL(string: "about:blank"))
        let quickID = try XCTUnwrap(
            windows.openQuickWindow(
                BrowserQuickWindowRequest(
                    url: url, spaceAssignment: BrowserSpaceRuntimeAssignment(space: sourceSpace),
                    targetWindowID: sourceRequest.id)))
        let assignment = BrowserSpaceRuntimeAssignment(space: targetSpace)
        try await waitUntil { windows.promoteQuickWindow(quickID, to: assignment) }

        XCTAssertNil(windows.quickWindow(quickID))
        XCTAssertEqual(source.shownSpace?.id, sourceSpace.id)
        XCTAssertEqual(source.shownTab?.id, sourceTabID)
        XCTAssertEqual(target.shownSpace?.id, targetSpace.id)
        let promotedTab = try XCTUnwrap(target.shownTab)
        XCTAssertNotEqual(promotedTab.id, targetTabID)
        XCTAssertEqual(promotedTab.url, url.absoluteString)
    }

    private func makeContext(workspaceKind: WorkspaceKind = .private) throws -> QuickWindowTestContext {
        let source = makeSpace(name: "Source")
        let destination = makeSpace(name: "Destination")
        let browser = BrowserStore(
            seed: SessionState.Seed(spaces: [source, destination]),
            credentialVault: InMemoryCredentialVault(),
            workspaceKind: workspaceKind,
            core: .hostingPages()
        )
        let pages = BrowserPagePool(
            browser: browser,
            workspaceKind: workspaceKind,
            usesEphemeralWebsiteDataStores: true
        )
        let assignment = BrowserSpaceRuntimeAssignment(space: source)
        let request = BrowserQuickWindowRequest(
            url: try XCTUnwrap(URL(string: "about:blank")), spaceAssignment: assignment)
        let spaceAccess = BrowserSpaceAccessController(
            authenticator: BrowserPreviewAuthenticator(result: true)
        )
        // The core refuses a locked Space's pages through the same grants.
        browser.attachSpaceAccess(spaceAccess)
        let window = try XCTUnwrap(
            BrowserTransientWindow(
                id: request.id, showing: request.initialURL, in: assignment, presentation: .quickWindow,
                browser: browser, windowID: nil))
        return QuickWindowTestContext(
            source: source,
            destination: destination,
            browser: browser,
            pages: pages,
            spaceAccess: spaceAccess,
            model: BrowserQuickWindowModel(
                request: request, window: window, pages: pages, supportsLivePagePromotion: false)
        )
    }

    private func makeSpace(name: String) -> SpaceState.Seed {
        let tab = TabState.Seed.startPage()
        return SpaceState.Seed(
            name: name,
            symbol: "circle",
            accent: .indigo,
            folders: [],
            tabs: [tab]
        )
    }

    private struct QuickWindowTestContext {
        let source: SpaceState.Seed
        let destination: SpaceState.Seed
        let browser: BrowserStore
        let pages: BrowserPagePool
        let spaceAccess: BrowserSpaceAccessController
        let model: BrowserQuickWindowModel
    }
}
