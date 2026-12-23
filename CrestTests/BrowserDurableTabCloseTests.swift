import XCTest

@testable import Crest

@MainActor
final class BrowserDurableTabCloseTests: XCTestCase {
    func testBatchUnloadClearsOnlyTheSelectionThatApproved() throws {
        let context = try makeContext(placement: .saved)
        let browser = context.browser
        let gate = DeferredDismissal()
        browser.family.pageDismissalAuthorizer = gate
        let access = BrowserSpaceAccessController()
        let pages = BrowserSidebarPageAccess(
            pages: BrowserPagePool(browser: browser), browser: browser, spaceAccess: access)
        let list = try XCTUnwrap(
            browser.sidebarListContext(
                for: XCTUnwrap(browser.shownSpace).id, spaceAccess: access, pageAccess: pages))
        let menu = BrowserSidebarMenuHost(
            context: list, assignment: list.assignment,
            layoutDirection: .leftToRight, allowsMultiSelection: true, sidebarInteraction: nil,
            editing: BrowserSidebarMenuEditing(rename: {}, changeIcon: {}), confirmDeletion: nil)
        let selection = browser.tabMultiSelection
        let units = [[context.tab.id], [context.copy.id]]
        selection.selectAll(units: units)
        let unload = try XCTUnwrap(
            menu.rows(for: .tab(context.tab.id)).compactMap(\.unloadChoice).first)
        let original = selection.selectedItems

        menu.choose(unload)
        XCTAssertNotNil(gate.pending)
        XCTAssertEqual(selection.selectedItems, original)
        XCTAssertFalse(gate.resolve(false))
        XCTAssertEqual(selection.selectedItems, original)

        menu.choose(unload)
        selection.selectForKeyboard(context.copy.id, units: units)
        XCTAssertTrue(gate.resolve(true))
        XCTAssertEqual(selection.selectedItems, [.tab(context.copy.id)])

        selection.selectAll(units: units)
        menu.choose(unload)
        XCTAssertTrue(gate.resolve(true))
        XCTAssertTrue(selection.selectedItems.isEmpty)
    }

    func testDeferredCloseOnlyArchivesAfterApproval() throws {
        let context = try makeContext(placement: .current)
        let gate = DeferredDismissal()
        context.browser.family.pageDismissalAuthorizer = gate
        let original = context.browser.sessionSeed
        XCTAssertFalse(context.browser.closeTab(context.tab.id))
        XCTAssertEqual(context.browser.sessionSeed, original)
        XCTAssertFalse(gate.resolve(false))
        XCTAssertEqual(context.browser.sessionSeed, original)
        XCTAssertFalse(context.browser.closeTab(context.tab.id))
        XCTAssertTrue(gate.resolve(true))
        XCTAssertFalse(context.browser.shownSpace!.tabs.contains(context.tab.id))
        XCTAssertTrue(context.browser.shownSpace!.archive.contains(tabID: context.tab.id))
    }

    /// Close Tab pressed with the palette open puts only the palette away, as
    /// Escape does; picked in the palette, it closes the shown tab.
    func testCloseTabWithPaletteOpenClosesOnlyThePalette() throws {
        let address = try XCTUnwrap(URL(string: "https://example.com"))
        let shown = TabState.Seed(title: "Shown", url: address, placement: .current)
        let other = TabState.Seed(title: "Other", url: address, placement: .current)
        let space = SpaceState.Seed(
            name: "Shown", symbol: "circle", accent: .indigo, folders: [], tabs: [shown, other])
        let browser = BrowserStore.hostingPages(
            SessionState.Seed(spaces: [space]), showing: space.id, tabs: [space.id: shown.id])
        let chrome = BrowserChromeState()
        let actions = BrowserCommandActions(
            browser: browser, pages: BrowserPagePool(browser: browser), chrome: chrome, windows: nil)
        chrome.presentCommandPalette()

        actions.perform(.closeTabOrWindow)

        XCTAssertFalse(chrome.isCommandPalettePresented)
        XCTAssertTrue(try XCTUnwrap(browser.spaceModel(space.id)).tabs.contains(shown.id))

        chrome.presentCommandPalette()
        actions.paletteRegistry(shortcuts: nil).perform(.closeTabOrWindow)

        let closed = try XCTUnwrap(browser.spaceModel(space.id))
        XCTAssertFalse(closed.tabs.contains(shown.id))
        XCTAssertTrue(closed.archive.contains(tabID: shown.id))
    }

    /// Clear Other Tabs keeps the shown tab open and Clear All Tabs takes it too.
    func testOnlyClearAllTabsTakesTheShownTab() throws {
        let context = try makeContext(placement: .current)
        let browser = context.browser
        let actions = BrowserCommandActions(
            browser: browser, pages: BrowserPagePool(browser: browser), chrome: BrowserChromeState(), windows: nil)

        actions.perform(.clearOtherTabs)

        let space = try XCTUnwrap(browser.shownSpace)
        XCTAssertTrue(space.tabs.contains(context.tab.id))
        XCTAssertTrue(space.archive.contains(tabID: context.copy.id))

        actions.perform(.clearAllTabs)

        XCTAssertTrue(try XCTUnwrap(browser.shownSpace).archive.contains(tabID: context.tab.id))
    }

    private final class DeferredDismissal: BrowserPageDismissalAuthorizing {
        // MARK: - Variables

        var pending: (@MainActor () -> Bool)?
        var completion: (@MainActor (Bool) -> Void)?

        // MARK: - Actions - Dismissal

        func performDismissal(
            of assignments: [BrowserTabRuntimeAssignment], unloading: [BrowserTabRuntimeAssignment],
            in browser: BrowserStore,
            completion: @escaping @MainActor (Bool) -> Void,
            operation: @escaping @MainActor () -> Bool
        ) -> Bool {
            pending = operation
            self.completion = completion
            return false
        }
        func resolve(_ allowed: Bool) -> Bool {
            let operation = pending
            pending = nil
            let completed = completion
            completion = nil
            let closed = allowed && operation?() == true
            completed?(closed)
            return closed
        }
    }

    private func makeContext(placement: TabPlacement) throws -> Context {
        let root = try XCTUnwrap(URL(string: "https://example.com/root"))
        let child = try XCTUnwrap(URL(string: "https://example.com/child"))
        let tab = TabState.Seed(title: "Durable", url: child, savedURL: root, placement: placement)
        let copy = TabState.Seed(title: "Independent copy", url: child, placement: .current)
        let space = SpaceState.Seed(
            name: "Test", symbol: "circle", accent: .indigo,
            folders: [], tabs: [tab, copy]
        )
        let browser = BrowserStore.hostingPages(
            SessionState.Seed(spaces: [space]),
            showing: space.id, tabs: [space.id: tab.id]
        )
        return Context(browser: browser, tab: tab, copy: copy)
    }

    private struct Context {
        let browser: BrowserStore
        let tab: TabState.Seed
        let copy: TabState.Seed
    }
}

extension MenuRow {
    /// The choice of the row that unloads a selection's pages, or nil for any other row.
    fileprivate var unloadChoice: MenuChoice? {
        guard case .menuActionRow(let row) = self, case .selectionMenuChoice(let choice) = row.choice,
            choice.action == .unload
        else { return nil }
        return row.choice
    }
}
