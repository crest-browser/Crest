import Foundation

/// Performs a window's actions on the selection its sidebar captured. Whether
/// an action is offered, and what the person is told when one is refused, are
/// the core's answers; closing pages first asks the person to leave them.
@MainActor
struct BrowserTabBatchActions {
    // MARK: - Variables

    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController

    // MARK: - Actions - Performing

    /// What the person is told the action would be refused for, or nil when
    /// the core would take it.
    func reason(_ batch: BrowserTabBatch) -> String? { browser.refusal(of: batch)?.placementExplanation }

    /// Performs the action, and answers whether the core took it; a refusal
    /// is shown in the selection's message instead.
    @discardableResult
    func perform(_ batch: BrowserTabBatch, for request: BrowserCapturedSelection) -> Bool {
        guard batch.closesPages else { return send(batch, for: request) }
        if let reason = reason(batch) {
            browser.tabMultiSelection.message = reason
            return false
        }
        let assignments = request.ids.map {
            BrowserTabRuntimeAssignment(
                tabID: $0, spaceID: request.assignment.spaceID, profileID: request.assignment.profileID)
        }
        return browser.performPageDismissal(of: assignments) { send(batch, for: request) }
    }

    /// Archives the captured open tabs together and offers the window's Undo
    /// for them: its notice says `message`, and Edit › Undo calls it
    /// `actionName`. Answers whether they went at once, as `perform` does.
    @discardableResult
    func archive(_ request: BrowserCapturedSelection, saying message: String, named actionName: String) -> Bool {
        let clearing = archiving(
            request.ids, in: request.assignment, as: UUID(), saying: message, named: actionName)
        return perform(browser.closing(request, as: clearing), for: request)
    }

    /// Open tabs of `space` archived together, which the core remembers as
    /// `id`. Done again, it shows their Space, as Undo does, archives those of
    /// them still there as they stand by then and asks their pages again. Once
    /// some have gone, its notice counts the ones it archives.
    func archiving(
        _ tabIDs: [UUID], in space: BrowserSpaceRuntimeAssignment, as id: UUID, saying message: String,
        named actionName: String
    ) -> BrowserTabsClearing {
        BrowserTabsClearing(id: id, space: space, message: message, actionName: actionName) { [spaceAccess] browser in
            guard let open = browser.unlockedSpace(matching: space, accessController: spaceAccess),
                let request = BrowserSidebarSelection.capture(tabIDs.map { .tab($0) }, in: open, of: browser),
                !request.ids.isEmpty
            else { return false }
            // The core acts on a selection only in a Space the window presents.
            if !browser.presentsSpace(space.spaceID) { browser.selectSpace(space.spaceID) }
            return BrowserTabBatchActions(browser: browser, spaceAccess: spaceAccess)
                .archive(
                    request, saying: request.ids.count == tabIDs.count ? message : request.archivedMessage,
                    named: actionName)
        }
    }

    private func send(_ batch: BrowserTabBatch, for request: BrowserCapturedSelection) -> Bool {
        do {
            try browser.send(batch, for: request)
            return true
        } catch {
            browser.tabMultiSelection.message = error.placementExplanation
            return false
        }
    }

    /// Copies the selected pages' addresses, when every selected tab is a
    /// page the core would keep loaded.
    func copyLinks(_ request: BrowserCapturedSelection) {
        if let reason = reason(browser.keepingLoaded(request, false)) {
            browser.tabMultiSelection.message = reason
            return
        }
        let links = BrowserTabOrganizationAction(browser: browser, spaceAccess: spaceAccess)
        var copied: [BrowserCopiedLink] = []
        for id in request.ids {
            guard
                let url = links.linkURL(
                    for: BrowserTabRuntimeAssignment(
                        tabID: id, spaceID: request.assignment.spaceID, profileID: request.assignment.profileID))
            else {
                browser.tabMultiSelection.message =
                    Rejection.webPagesOnly(WebPagesOnly(tabID: id)).placementExplanation
                return
            }
            copied.append(browser.core.linkToCopy(url))
        }
        BrowserPageLinkClipboard.copy(copied)
    }
}
