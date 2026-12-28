import WebKit
import XCTest

@testable import CrestMobile

@MainActor
final class MobileBrowserRootModelTests: XCTestCase {
    func testLockImmediatelyRevokesRetainedPageActionsBeforeReconciliation() async throws {
        var space = makeSpace(index: 52)
        space.settings.accessPolicy = .deviceOwnerAuthentication
        let access = BrowserSpaceAccessController(authenticator: MobileRootDeviceAuthenticator())
        let fixture = makeFixture(
            spaces: [space], selectedSpaceID: space.id,
            startupBehavior: .lastActiveTab, spaceAccess: access
        )
        let unlocked = await access.unlock(try XCTUnwrap(fixture.browser.spaceModel(space.id)))
        XCTAssertTrue(unlocked)
        fixture.model.presentationChanged(to: .regular)
        await fixture.model.prepareBrowser()
        let page = try XCTUnwrap(fixture.model.selectedPage)
        let actions = try XCTUnwrap(fixture.model.selectedPageActions)
        XCTAssertTrue(actions.isAvailable)
        let session = fixture.browser.sessionSeed

        access.lock(space.id)
        actions.presentFind()
        fixture.model.synchronizePageMetadata(isAddressEditing: false)

        XCTAssertTrue(fixture.pages.activePage === page)
        XCTAssertNil(fixture.model.selectedPage)
        XCTAssertFalse(actions.isAvailable)
        XCTAssertNil(actions.pageAssignment)
        XCTAssertNil(actions.activeURL)
        XCTAssertFalse(page.isFindPresented)
        XCTAssertEqual(fixture.browser.sessionSeed, session)

        let unlockedAgain = await access.unlock(try XCTUnwrap(fixture.browser.spaceModel(space.id)))
        XCTAssertTrue(unlockedAgain)
        XCTAssertTrue(actions.isAvailable)
        XCTAssertTrue(actions.activePage === page)
    }

    /// Temporary: runs each moved command in a window and checks what it left.
    func testCommandProbe() async throws {
        let folder = FolderState.Seed(id: UUID(fixed: 9001), title: "Work", location: .saved, isCollapsed: false)
        func tab(_ n: Int, _ placement: TabPlacement = .current, folder: UUID? = nil) -> TabState.Seed {
            TabState.Seed(
                id: UUID(fixed: 9100 + n), title: "Tab \(n)", url: URL(string: "https://example.com/\(n)"),
                placement: placement, folderID: folder)
        }
        var first = makeSpace(index: 71)
        first.folders = [folder]
        first.tabs = [tab(1), tab(2), tab(3), tab(4), tab(5, .saved, folder: folder.id)]
        var second = makeSpace(index: 72)
        second.tabs = [tab(21), tab(22)]
        let fixture = makeFixture(
            spaces: [first, second], selectedSpaceID: first.id, startupBehavior: .lastActiveTab)
        let model = fixture.model
        let browser = fixture.browser
        let transient = BrowserTransientBrowsingCoordinator()
        var tabPreparations = 0
        var spacePreparations = 0
        for presentation in [MobileBrowserPresentation.regular, .compact] {
            model.presentationChanged(to: presentation)
            await model.prepareBrowser()
            func context() -> MobileBrowserCommandContext {
                model.commandContext(
                    transientBrowsing: transient, layoutDirection: .leftToRight, usesPageToolbars: true,
                    togglePrivateBrowsing: {}, openInPrivateBrowsing: { _ in }, openNewTab: {}, openLocation: {},
                    prepareForSelectionSynchronization: { tabPreparations += 1 },
                    prepareForSpaceSwitch: { spacePreparations += 1 }, toggleSidebar: {}, presentHistory: {},
                    presentArchive: {}, presentDownloads: {})
            }
            func run(_ command: BrowserCommand, _ line: UInt = #line) {
                let could = context().canPerform(command)
                XCTAssertTrue(could, "\(presentation) cannot perform \(command.name)", line: line)
                XCTAssertTrue(context().perform(command), line: line)
                let title: String = browser.shownTab?.title ?? "none"
                let cards: Int = browser.shownCards.count
                let space: String = String(describing: browser.shownSpace?.id)
                let page: Bool = fixture.navigation.compactShowsPage
                print("PROBE", command.name, title, cards, space, model.address, page, tabPreparations, spacePreparations)
                XCTAssertEqual(model.address, browser.shownTab?.url ?? "", "\(command.name)", line: line)
            }
            let start = try XCTUnwrap(browser.shownTab?.id)
            run(.nextTab)
            XCTAssertNotEqual(browser.shownTab?.id, start)
            run(.previousTab)
            XCTAssertEqual(browser.shownTab?.id, start)
            run(.mostRecentTab)
            run(.mostRecentTabBackward)
            let select2 = try XCTUnwrap(BrowserCommand.selecting(.tab, number: 2))
            let target = context().numberedSelections[select2]?.tabID
            if browser.shownTab?.id != target {
                run(select2)
                XCTAssertEqual(browser.shownTab?.id, target)
            }
            let count = try XCTUnwrap(browser.shownSpace?.tabs.models.count)
            run(.duplicateTab)
            XCTAssertEqual(browser.shownSpace?.tabs.models.count, count + 1)
            run(.archiveTab)
            XCTAssertEqual(browser.shownSpace?.tabs.models.count, count)
            run(.reopenClosedTab)
            XCTAssertEqual(browser.shownSpace?.tabs.models.count, count + 1)
            run(.closeTabOrWindow)
            XCTAssertEqual(browser.shownSpace?.tabs.models.count, count)
            let placement = browser.shownTab?.placement
            run(.toggleSelectedTabSaved)
            XCTAssertNotEqual(browser.shownTab?.placement, placement)
            run(.toggleSelectedTabSaved)
            XCTAssertEqual(browser.shownTab?.placement, .current)
            if !context().canPerform(.splitWithNextTab) { run(.previousTab) }
            run(.splitWithNextTab)
            XCTAssertEqual(browser.shownCards.count, 2)
            let focused = browser.shownTab?.id
            run(.focusNextSplitCard)
            XCTAssertNotEqual(browser.shownTab?.id, focused)
            run(.focusPreviousSplitCard)
            XCTAssertEqual(browser.shownTab?.id, focused)
            let order = browser.shownCards.map(\.id)
            XCTAssertNotEqual(
                context().canPerform(.moveSplitCardLeft), context().canPerform(.moveSplitCardRight))
            run(context().canPerform(.moveSplitCardLeft) ? .moveSplitCardLeft : .moveSplitCardRight)
            XCTAssertEqual(browser.shownCards.map(\.id), order.reversed())
            run(.separateSplitTabs)
            XCTAssertEqual(browser.shownCards.count, 1)
            if !context().canPerform(.splitWithNextTab) { run(.previousTab) }
            run(.splitWithNextTab)
            run(.removeTabFromSplit)
            XCTAssertEqual(browser.shownCards.count, 1)
            if presentation == .regular {
                run(.collapseAllFolders)
                XCTAssertFalse(context().canPerform(.collapseAllFolders))
            }
            let step = browser.spaceStep?.id
            run(.nextSpace)
            XCTAssertEqual(browser.shownSpace?.id, second.id)
            XCTAssertNotEqual(browser.spaceStep?.id, step)
            run(.previousSpace)
            XCTAssertEqual(browser.shownSpace?.id, first.id)
            run(try XCTUnwrap(BrowserCommand.selecting(.space, number: 2)))
            XCTAssertEqual(browser.shownSpace?.id, second.id)
            run(try XCTUnwrap(BrowserCommand.selecting(.space, number: 1)))
            XCTAssertEqual(browser.shownSpace?.id, first.id)
            if presentation == .compact {
                // Picking the shown tab by number opens its page from the tab viewer.
                fixture.navigation.showTabViewer()
                XCTAssertFalse(fixture.navigation.compactShowsPage)
                let shown = context().numberedSelections.first { $0.value.tabID == browser.shownTab?.id }?.key
                if let shown {
                    run(shown)
                    XCTAssertTrue(fixture.navigation.compactShowsPage)
                } else {
                    print("PROBE no number reaches the shown tab")
                }
                run(.clearOtherTabs)
                run(.clearAllTabs)
                XCTAssertFalse(context().canPerform(.clearAllTabs))
            }
        }
    }

    func testBackProbe() async throws {
        var space = makeSpace(index: 81)
        space.tabs = [
            TabState.Seed(title: "Page", url: URL(string: "https://example.com/"), placement: .current)
        ]
        let fixture = makeFixture(spaces: [space], selectedSpaceID: space.id, startupBehavior: .lastActiveTab)
        fixture.model.presentationChanged(to: .regular)
        await fixture.model.prepareBrowser()
        fixture.pages.select()
        let page = try XCTUnwrap(fixture.model.selectedPage)
        func context() -> MobileBrowserCommandContext {
            fixture.model.commandContext(
                transientBrowsing: BrowserTransientBrowsingCoordinator(), layoutDirection: .leftToRight,
                usesPageToolbars: true, togglePrivateBrowsing: {}, openInPrivateBrowsing: { _ in }, openNewTab: {},
                openLocation: {}, prepareForSelectionSynchronization: {}, prepareForSpaceSwitch: {},
                toggleSidebar: {}, presentHistory: {}, presentArchive: {}, presentDownloads: {})
        }
        func settle(_ done: () -> Bool) async throws {
            for _ in 0..<150 where !done() { try await Task.sleep(for: .milliseconds(200)) }
        }
        try await settle { page.live.documentURL?.path == "/" && !page.live.isLoading }
        page.corePage.load(try XCTUnwrap(URL(string: "https://example.com/second")))
        try await settle { page.live.documentURL?.path == "/second" && !page.live.isLoading && page.live.canGoBack }
        print("PROBE loaded \(String(describing: page.live.documentURL)) back=\(page.live.canGoBack)")
        XCTAssertTrue(context().perform(.back))
        try await settle { page.live.documentURL?.path == "/" && page.live.canGoForward }
        XCTAssertEqual(page.live.documentURL?.path, "/")
        XCTAssertTrue(context().perform(.forward))
        try await settle { page.live.documentURL?.path == "/second" }
        XCTAssertEqual(page.live.documentURL?.path, "/second")
    }

    private func makeFixture(
        spaces: [SpaceState.Seed],
        selectedSpaceID: UUID,
        workspaceKind: WorkspaceKind = .persistent,
        startupBehavior: StartupBehavior,
        spaceAccess: BrowserSpaceAccessController = BrowserSpaceAccessController()
    ) -> MobileBrowserRootFixture {
        let browser = BrowserStore.hostingPages(
            SessionState.Seed(spaces: spaces),
            showing: selectedSpaceID,
            // Every Space shows its first tab, as a window restoring them would.
            tabs: Dictionary(
                uniqueKeysWithValues: spaces.compactMap { space in space.tabs.first.map { (space.id, $0.id) } }),
            workspaceKind: workspaceKind,
            core: .hostingPages(contentRuleLists: EmptyMobileRootContentRuleListProvider())
        )
        let pages = MobileBrowserPageStore(
            browser: browser,
            workspaceKind: workspaceKind,
            usesEphemeralWebsiteDataStores: true
        )
        let navigation = MobileBrowserNavigationState()
        browser.attachSpaceAccess(spaceAccess)
        let model = MobileBrowserRootModel(
            browser: browser,
            pages: pages,
            navigation: navigation,
            spaceAccess: spaceAccess,
            windowState: nil,
            startupBehavior: startupBehavior,
            persistedSidebarWidth: MobileBrowserRootLayout.defaultRegularSidebarWidth
        )
        return MobileBrowserRootFixture(
            browser: browser,
            pages: pages,
            navigation: navigation,
            model: model
        )
    }

    private func makeSpace(index: Int) -> SpaceState.Seed {
        let tab = TabState.Seed.startPage(
            id: UUID(fixed: index * 10 + 1),
            placement: .current
        )
        return SpaceState.Seed(
            id: UUID(fixed: index * 10 + 2),
            profileID: UUID(fixed: index * 10 + 3),
            name: "Space \(index)",
            symbol: "circle",
            accent: .indigo,
            folders: [],
            tabs: [tab]
        )
    }

}

@MainActor
private struct MobileBrowserRootFixture {
    let browser: BrowserStore
    let pages: MobileBrowserPageStore
    let navigation: MobileBrowserNavigationState
    let model: MobileBrowserRootModel
}

@MainActor
private final class EmptyMobileRootContentRuleListProvider:
    BrowserContentRuleListProviding
{
    func balancedRuleLists() async throws -> [WKContentRuleList] { [] }
}

@MainActor
private final class MobileRootDeviceAuthenticator: BrowserDeviceAuthenticating {
    func authenticate(reason: String) async throws -> Bool { true }
}
