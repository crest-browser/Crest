import AppKit

/// Does in a browser window what the core asks of it. What a window without
/// tabs of its own does another way, its own performer says instead: see
/// `BrowserMacQuickWindowActionPerformer` and
/// `BrowserMacApplicationActionPerformer`.
@MainActor
class BrowserMacActionPerformer: ApplePlatformActionPerformer {
    // MARK: - Variables

    let browser: BrowserStore
    let pages: BrowserPagePool
    let chrome: BrowserChromeState
    /// The shell's windows, which the ones the core asks for open among; nil
    /// where no window can open, such as in a test.
    private(set) weak var windows: BrowserMacWindows?
    let spaceAccess: BrowserSpaceAccessController

    /// The page the window shows, even under a Peek.
    var shownPage: BrowserPage? { pages.activePage }

    /// The window the performer works in.
    var nativeWindow: NSWindow? { pages.presentationWindow }

    /// The window a new one is a copy of, and a Quick Window it opens hands its
    /// page back to.
    var sourceWindowID: UUID? { browser.windowID }

    /// The window whose Space receives a tab Crest draws itself.
    func windowForTab() -> BrowserMacActionPerformer? { self }

    // MARK: - Initializers

    init(
        browser: BrowserStore, pages: BrowserPagePool, chrome: BrowserChromeState, windows: BrowserMacWindows?,
        spaceAccess: BrowserSpaceAccessController
    ) {
        self.browser = browser
        self.pages = pages
        self.chrome = chrome
        self.windows = windows
        self.spaceAccess = spaceAccess
    }

    // MARK: - Actions - Lookup

    func page(_ id: UUID) -> BrowserPage? {
        pages.livePages.first { $0.corePage.id == id }
    }

    /// The Space `id` names, or else the one the window shows, unless a lock
    /// keeps it.
    func unlockedSpace(_ id: UUID?) -> SpaceModel? {
        guard let space = id.flatMap { browser.spaceModel($0) } ?? browser.shownSpace, !spaceAccess.isLocked(space)
        else {
            return nil
        }
        return space
    }

    // MARK: - Actions - Windows

    /// The new window copies the one it opens from, which shows the Space.
    func openNormalWindow(_ value: OpenNormalWindow) {
        windows?.open(.normal(sourceWindowID: sourceWindowID), activation: .key)
    }

    func openBlankWindow(_ value: OpenBlankWindow) {
        guard let space = unlockedSpace(value.spaceID) else { return }
        windows?.open(
            .temporary(sourceWindowID: sourceWindowID, assignment: BrowserSpaceRuntimeAssignment(space: space)),
            activation: .key)
    }

    func openQuickWindow(_ value: OpenQuickWindow) {
        guard let space = value.spaceID.flatMap { browser.spaceModel($0) } ?? browser.shownSpace else { return }
        openQuickWindow(value, in: BrowserSpaceRuntimeAssignment(space: space), handingBackTo: sourceWindowID)
    }

    /// Opens a Quick Window in `assignment` on the link `value` names, or an
    /// empty one, which hands its page back to the window `targetWindowID`.
    final func openQuickWindow(
        _ value: OpenQuickWindow, in assignment: BrowserSpaceRuntimeAssignment, handingBackTo targetWindowID: UUID?
    ) {
        guard let url = value.initialURL.flatMap(URL.init(string:)), ExternalWebLink.accepts(url) else {
            windows?.openQuickWindow(.empty(spaceAssignment: assignment, targetWindowID: targetWindowID))
            return
        }
        windows?.openQuickWindow(
            BrowserQuickWindowRequest(url: url, spaceAssignment: assignment, targetWindowID: targetWindowID))
    }

    func openPrivateWindow(_ value: OpenPrivateWindow) {
        if let url = value.initialURL.flatMap(URL.init(string:)) {
            windows?.openInPrivateWindow(url)
        } else {
            windows?.openPrivateWindow()
        }
    }

    /// Closes the window as its own Close button does, which asks its pages.
    func closeHostWindow(_ value: CloseHostWindow) {
        nativeWindow?.performClose(nil)
    }

    // MARK: - Actions - Palette

    func openNewTabPalette(_ value: OpenNewTabPalette) {
        chrome.openNewTab(isStartPageSelected: browser.shownTab?.surface == .startPage)
    }

    /// Edits the shown tab's address, or puts the editor away when it is
    /// already showing, as pressing its keys again does. A locked Space's
    /// address stays its own.
    func openLocationPalette(_ value: OpenLocationPalette) {
        if let space = browser.shownSpace, spaceAccess.isLocked(space) { return }
        chrome.editLocation(value.initialAddress ?? "")
    }

    func dismissPalette(_ value: DismissPalette) {
        chrome.dismissCommandPalette()
    }

    func chooseLocalDocuments(in assignment: BrowserSpaceRuntimeAssignment, format: BrowserPageArchiveFormat) {
        let window = nativeWindow
        Task { [pages, chrome] in
            let panel = NSOpenPanel()
            panel.allowedContentTypes = format.openableContentTypes
            panel.allowsMultipleSelection = true
            panel.canChooseDirectories = false
            panel.canChooseFiles = true
            panel.title = String(localized: "Open File")
            panel.prompt = String(localized: "Open")
            let response = if let window { await panel.beginSheetModal(for: window) } else { panel.runModal() }
            guard response == .OK, pages.openLocalDocuments(panel.urls, in: assignment) else { return }
            chrome.dismissCommandPalette()
        }
    }

    // MARK: - Actions - In front of the tab

    func closePeek(_ value: ClosePeek) {
        _ = pages.closePeek()
    }

    func closeSidebarSelection(_ value: CloseSidebarSelection) {
        guard let request = pages.closingSidebarSelection else { return }
        browser.perform(.archive, for: request)
    }

    // MARK: - Actions - Chrome

    func toggleSidebar(_ value: ToggleSidebar) {
        if chrome.columnVisibility == .detailOnly { chrome.showSidebar() } else { chrome.hideSidebar() }
    }

    func togglePageOnly(_ value: TogglePageOnly) {
        chrome.togglePageOnly()
    }

    func toggleLibrary(_ value: ToggleLibrary) {
        chrome.utilityPresentation.toggleLibrary()
    }

    func toggleUtility(_ value: ToggleUtility) {
        guard let surface = BrowserUtilitySurface.of(value.surface) else { return }
        chrome.toggleUtility(surface)
    }

    func presentUtility(_ value: PresentUtility) {
        guard let surface = BrowserUtilitySurface.of(value.surface) else { return }
        chrome.presentUtility(surface)
    }

    func showSpaceForShortcut(_ value: ShowSpaceForShortcut) {
        chrome.requestSpaceShortcutSidebar()
    }

    /// Lays the layout editor over the window, or takes it away while it
    /// shows. A site's request keeps the place it asks from, which the editor
    /// would cover.
    func presentLayoutEditor(_ value: PresentLayoutEditor) {
        leaveSpaceManager()
        guard chrome.layoutEditor != nil || pages.pendingPermissionRequestID == nil else {
            return show(.layoutWaitsOnPermission)
        }
        chrome.toggleLayoutEditor(with: browser.core)
    }

    func openSettings(_ value: OpenSettings) {
        openTab { $0.openSettings() }
    }

    func openGettingStarted(_ value: OpenGettingStarted) {
        openTab { $0.openGettingStarted() }
    }

    private func openTab(_ open: (BrowserStore) -> UUID?) {
        guard let window = windowForTab() else { return }
        window.leaveSpaceManager()
        guard open(window.browser) != nil else { return }
        window.pages.select()
    }

    /// The standard About panel, crediting the engine that owns the process.
    func showAbout(_ value: ShowAbout) {
        var options: [NSApplication.AboutPanelOptionKey: Any] = [
            .applicationName: ProductIdentity.name,
            .applicationVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                ?? "",
            .applicationIcon: NSApp.applicationIconImage as Any,
        ]
        if let credits = windows?.engineCredits { options[.credits] = NSAttributedString(string: credits) }
        NSApp.orderFrontStandardAboutPanel(options: options)
    }

    func checkForUpdates(_ value: CheckForUpdates) {
        windows?.checkForUpdates()
    }

    /// The Space manager covers what the window shows next.
    private func leaveSpaceManager() {
        if browser.showsSpaceManager { browser.presentSpaceManager(false) }
    }

    // MARK: - Actions - Library

    func openDownload(_ id: UUID, in destination: DownloadDestination) {
        guard let download = pages.downloadCenter.item(id), download.phase.isComplete, let url = download.destinationURL
        else { return }
        destination.send(url, to: BrowserWorkspaceFileOpener())
    }

    // MARK: - Actions - Page

    func reloadShownTab() {
        pages.reload(.standard)
    }

    func focusUtilitySearch() -> Bool {
        guard chrome.showsUtilitySearch, unlockedSpace(nil) != nil else { return false }
        chrome.utilityPresentation.focusSearch()
        return true
    }

    /// Translates the whole page, which its translation toolbar then follows.
    func translateHostPage(_ value: TranslateHostPage) {
        page(value.pageID)?.translation.present()
    }

    func toggleDeveloperToolbar(_ value: ToggleDeveloperToolbar) {
        guard let page = page(value.pageID) else { return }
        page.setDeveloperToolbarVisible(!page.isDeveloperModeEnabled)
    }

    func showWebInspector(_ value: ShowWebInspector) {
        page(value.pageID)?.showWebInspector()
    }

    func showWebInspectorPanel(_ value: ShowWebInspectorPanel) {
        page(value.pageID)?.toggleDeveloperPanel(value.panel)
    }

    func selectDeveloperViewport(_ value: SelectDeveloperViewport) {
        page(value.pageID)?.showViewport(value.preset)
    }

    func copyFullPageCapture(_ value: CopyFullPageCapture) {
        page(value.pageID)?.copyFullPageCapture()
    }

    func savePortraitCapture(_ value: SavePortraitCapture) {
        page(value.pageID)?.savePortraitCapture(width: value.width)
    }

    func togglePageCapture(_ value: TogglePageCapture) {
        page(value.pageID)?.toggleRegionCapture()
    }

    /// The sheet comes out of the button that asked, or out of the page where
    /// none did, as from the menu bar.
    func shareHostPage(_ value: ShareHostPage) {
        let origin = chrome.commandOrigin
        page(value.pageID)?.sharePage(from: origin?.view, edge: origin?.openingRectEdge ?? .minY)
    }

    // MARK: - Actions - Site Controls

    func presentExtensions(_ value: PresentExtensions) {
        showSiteControls(.extensions, of: value.pageID)
    }

    func presentSiteControls(_ destination: SiteControlsPage?, for page: BrowserPage) {
        chrome.requestSiteControls(destination, for: page)
    }

    /// Opens the next extension's popup over the page in front, or over the
    /// window when it shows no page, or closes the popup after the last.
    func openNextExtension(_ value: OpenNextExtension) {
        openNextExtension(in: unlockedSpace(nil), page: pages.commandPage)
    }

    final func openNextExtension(in space: SpaceModel?, page: BrowserPage?) {
        guard let space else { return }
        windows?.engineHost.openNextExtension(in: space, page: page, window: nativeWindow)
    }

    // MARK: - Actions - Extensions

    func confirmRemoveExtension(_ value: ConfirmRemoveExtension) {
        windows?.engineHost.extensionMenuAnswers?.confirmRemoval(of: value.extensionID, spaceID: value.spaceID)
    }

    func openExtensionSidePanel(_ value: OpenExtensionSidePanel) {
        windows?.engineHost.extensionMenuAnswers?.openMenuSidePanel()
    }

    func closeExtensionSidePanel(_ value: CloseExtensionSidePanel) {
        windows?.engineHost.extensionMenuAnswers?.closeMenuSidePanel()
    }

    /// The extension views follow the core's own record.
    func refreshExtensionActions(_ value: RefreshExtensionActions) {}

    // MARK: - Actions - Clipboard and notices

    func copyPlainText(_ value: CopyPlainText) {
        chrome.copy(value.text)
    }

    func show(_ notice: BrowserNotice) {
        chrome.showNotice(notice)
    }
}
