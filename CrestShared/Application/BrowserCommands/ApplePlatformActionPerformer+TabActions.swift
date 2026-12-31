import Foundation

extension ApplePlatformActionPerformer {
    // MARK: - Actions - Tabs

    func showRestoredTab(_ value: ShowRestoredTab) {
        guard browser.selectedSpaceID == value.spaceID else { return }
        selectRestoredTab(value.tabID)
    }

    func selectRestoredTab(_ tabID: UUID) {
        browser.selectTab(tabID)
        pages.select(at: .now)
    }

    func reloadHostTab(_ value: ReloadHostTab) {
        guard browser.shownTab?.id == value.tabID, browser.selectedSpaceID == value.spaceID else { return }
        reloadShownTab()
    }

    func returnHostTabToSavedAddress(_ value: ReturnHostTabToSavedAddress) {
        if pages.prepareReturnedTab(value) { presentReturnedTab() }
    }

    func presentReturnedTab() {
        pages.select(at: .now)
    }

    // MARK: - Actions - Find and translation

    /// The Library can take Find while its search is visible.
    func focusUtilitySearch() -> Bool { false }

    func presentFindInPage(_ value: PresentFindInPage) {
        guard !focusUtilitySearch() else { return }
        value.pageID.flatMap { page($0) }?.presentFind()
    }

    func findNextInPage(_ value: FindNextInPage) {
        value.pageID.flatMap { page($0) }?.findAgain(.forward)
    }

    func findPreviousInPage(_ value: FindPreviousInPage) {
        value.pageID.flatMap { page($0) }?.findAgain(.backward)
    }

    func toggleTranslationToolbar(_ value: ToggleTranslationToolbar) {
        guard let shownPage, !shownPage.readerModeState.isActive else { return }
        shownPage.translation.toggleToolbarVisibility()
    }

    // MARK: - Actions - Documents

    /// Capture the Space before opening the picker. Only offer archives the
    /// active engine can read.
    func openLocalFile(_ value: OpenLocalFile) {
        guard let space = browser.shownSpace else { return }
        chooseLocalDocuments(
            in: BrowserSpaceRuntimeAssignment(space: space),
            format: pages.activePage?.pageEngine.registration.archiveFormat ?? .registered)
    }

    func exportPageAsPdf(_ value: ExportPageAsPdf) {
        page(value.pageID)?.exportPDF()
    }

    func savePageAsWebArchive(_ value: SavePageAsWebArchive) {
        page(value.pageID)?.exportWebArchive()
    }

    func printHostPage(_ value: PrintHostPage) {
        page(value.pageID)?.printPage()
    }

    // MARK: - Actions - Site Controls

    func presentSiteControls(_ value: PresentSiteControls) {
        showSiteControls(nil, of: value.pageID)
    }

    func showPageQrCode(_ value: ShowPageQrCode) {
        showSiteControls(.qrCode, of: value.pageID)
    }

    func showSiteControls(_ destination: SiteControlsPage?, of pageID: UUID) {
        guard let page = page(pageID) else { return }
        presentSiteControls(destination, for: page)
    }
}
