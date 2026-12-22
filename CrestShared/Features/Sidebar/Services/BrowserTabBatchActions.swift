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

    /// Whether the core would take the action now.
    func isAvailable(_ batch: BrowserTabBatch) -> Bool { browser.canSend(batch) }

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

    private func send(_ batch: BrowserTabBatch, for request: BrowserCapturedSelection) -> Bool {
        do {
            try browser.send(batch, for: request)
            return true
        } catch {
            browser.tabMultiSelection.message = error.placementExplanation
            return false
        }
    }

    /// Files the selection into a new folder, or group, of `placement`'s
    /// section and answers that folder, so a caller can open its name for
    /// editing. The saved section opens once the folder exists, so the name
    /// never edits out of sight, and an action the core refuses leaves the
    /// section as the person had it. Answers nil when the core refused.
    func makeFolder(
        in placement: TabPlacement, isGroup: Bool = false, reselection: BrowserTabReselection = .items,
        for request: BrowserCapturedSelection
    ) -> UUID? {
        let folderID = UUID()
        let batch = browser.filingInNewFolder(
            request, folderID: folderID, in: placement, isGroup: isGroup, reselection: reselection)
        guard perform(batch, for: request) else { return nil }
        if placement == .saved { browser.setSavedTabsExpanded(true, matching: request.assignment) }
        return folderID
    }

    /// A refusal keeps the selection. If the person picked other rows while
    /// a page was asking to leave, approval keeps that new selection too.
    func unload(_ request: BrowserCapturedSelection, using pages: BrowserSidebarPageAccess) {
        let selection = browser.tabMultiSelection
        if let reason = reason(browser.keepingLoaded(request, false)) {
            selection.message = reason
            return
        }
        let revision = selection.interactionRevision
        pages.unloadPages(request.ids, request.assignment) {
            if selection.interactionRevision == revision { selection.clear() }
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
