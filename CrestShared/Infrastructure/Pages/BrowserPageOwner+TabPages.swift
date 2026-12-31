import Foundation

extension BrowserPageOwner {
    // MARK: - Actions - Presentation

    /// The cards the core shows beside the selected tab, or the tab alone.
    func presentedMembers(for tab: TabStateModel, in space: SpaceModel) -> [TabStateModel] {
        let members = browser.cards(in: space)
        return members.contains { $0.id == tab.id } ? members : [tab]
    }

    /// Reuses a native view only in the assignment it serves. On a cold
    /// open, the core takes back the archive's history before choosing the
    /// engine. A link from another page follows its opener instead.
    func page(for tab: BrowserPageTab, in space: SpaceModel, opener: UUID? = nil) -> BrowserTabOpening? {
        guard tab.state.nativeContent == nil else { return nil }
        let assignment = BrowserTabRuntimeAssignment(tabID: tab.id, spaceID: space.id, profileID: space.profileID)
        if let existing = host.page(matching: assignment) {
            existing.setCredentialAccessEnabled(space.settings.credentialPreferences.isEnabled)
            existing.updateNavigationContext(tab: tab)
            return BrowserTabOpening(page: existing, tabID: tab.id, state: nil, url: tab.url)
        }
        host.releaseMismatchedPage(of: tab.id)
        let kept = opener == nil ? host.tabState.envelope(for: assignment, expecting: tab.url) : nil
        if let history = kept?.history { browser.restoreTabHistory(history, in: space.id, for: tab.id) }
        guard let opened = browser.openPage(in: space.id, for: tab.id, opener: opener),
            let page = installPage(opened, for: tab, in: space)
        else { return nil }
        host.tabState.opened(assignment)
        return BrowserTabOpening(page: page, tabID: tab.id, state: kept?.restorableState, url: tab.url)
    }

    /// A page for a background load or a card that needs no activation.
    func loadedPage(for tab: TabStateModel, in space: SpaceModel) -> BrowserPlatformPage? {
        let card = BrowserPageTab(tab, images: browser.core.state.favicons)
        guard let opening = page(for: card, in: space) else { return nil }
        opening.start()
        return opening.page
    }

    func backgroundPage(for tab: TabStateModel, in space: SpaceModel) -> BrowserPlatformPage? {
        guard let page = loadedPage(for: tab, in: space) else { return nil }
        reconcileCredentialAccess()
        return page
    }

    /// A modified link starts its original request, including the opener's
    /// referrer and body, in place of the ordinary first load.
    func loadOpenedLink(
        _ registration: BrowserModifiedLinkRegistration, request: URLRequest, selecting: Bool, opener: UUID
    ) {
        let tab = BrowserPageTab(registration.tab, images: browser.core.state.favicons)
        guard let opening = page(for: tab, in: registration.space, opener: opener) else { return }
        opening.page.load(request)
        if selecting { select(at: .now) }
        reconcileCredentialAccess()
    }
}
