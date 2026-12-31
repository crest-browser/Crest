import Foundation

/// Does in one place, a window or the application, what the core asks of an
/// Apple app: what a command leaves to the platform, whichever key, menu,
/// button or palette row asked for it. What the Mac, iPhone and iPad do alike
/// is here, once. Each platform's performer says how it does the rest, so a
/// request the core adds doesn't build until each of them answers it.
@MainActor
protocol ApplePlatformActionPerformer: AnyObject, PlatformActionPerformer {
    associatedtype Pages: BrowserPageOwner

    var browser: BrowserStore { get }
    var pages: Pages { get }
    var shownPage: BrowserPlatformPage? { get }

    var quickWindowSource: BrowserQuickWindowRequest? { get }

    /// A platform can replace one native step without replacing how the command reaches it.
    func presentQuickWindow(_ url: URL?, in space: SpaceModel)
    func beginPrivateBrowsing()
    func openPrivately(_ url: URL)
    func focusUtilitySearch() -> Bool
    func presentReturnedTab()
    func selectRestoredTab(_ tabID: UUID)
    func reloadShownTab()
    func presentSiteControls(_ destination: SiteControlsPage?, for page: BrowserPlatformPage)
    func chooseLocalDocuments(in assignment: BrowserSpaceRuntimeAssignment, format: BrowserPageArchiveFormat)

    /// The loaded page the core calls `id`, while the place shows it.
    func page(_ id: UUID) -> BrowserPlatformPage?
    /// Hands the finished file of the download `id` to `destination`.
    func openDownload(_ id: UUID, in destination: DownloadDestination)
    /// Says `notice` where the person asked.
    func show(_ notice: BrowserNotice)
}

// MARK: - Actions - Following

extension ApplePlatformActionPerformer {
    /// Performs what the core asks of the performer's window from now on,
    /// while it is open.
    func follow() {
        browser.hasActionPerformer = true
        browser.core.follow(PlatformActionRequested.self, owner: self) { [weak self] requested in
            guard let self, let windowID = requested.windowID, browser.isOpen(as: windowID) else { return }
            requested.action.perform(on: self)
        }
    }

    /// A request only a platform with the thing it names can be asked, such as
    /// the compact toolbar of an iPhone. No command this one offers makes it,
    /// so one that arrives stops a debug build rather than doing nothing.
    func neverAsked(_ request: Any) {
        assertionFailure("Nothing this platform offers asks for \(request).")
    }
}

// MARK: - Actions - Windows

extension ApplePlatformActionPerformer {
    var quickWindowSource: BrowserQuickWindowRequest? { nil }

    /// An empty request opens an address field. A named Space or a link
    /// that has gone away must never become a different, empty request.
    func openQuickWindow(_ value: OpenQuickWindow) {
        guard let space = spaceForQuickWindow(value.spaceID) else { return }
        guard let address = value.initialURL else { return presentQuickWindow(nil, in: space) }
        guard let url = URL(string: address), ExternalWebLink.accepts(url) else { return }
        presentQuickWindow(url, in: space)
    }

    private func spaceForQuickWindow(_ id: UUID?) -> SpaceModel? {
        if let source = quickWindowSource, id == nil || id == source.spaceID {
            return browser.spaceModel(matching: source.assignment)
        }
        if let id { return browser.spaceModel(id) }
        return browser.shownSpace
    }

    func openPrivateWindow(_ value: OpenPrivateWindow) {
        guard let address = value.initialURL else { return beginPrivateBrowsing() }
        guard let url = URL(string: address) else { return }
        openPrivately(url)
    }
}

// MARK: - Actions - Pages

extension ApplePlatformActionPerformer {
    func page(_ id: UUID) -> BrowserPlatformPage? {
        pages.host.livePages.first { $0.corePage.id == id }
    }

    func reloadHostPage(_ value: ReloadHostPage) {
        reload(value.pageID, with: .standard)
    }

    func reloadHostPageFromOrigin(_ value: ReloadHostPageFromOrigin) {
        reload(value.pageID, with: .fromOrigin)
    }

    /// Loads the page again, once the blocking its site has now is in its
    /// engine when a command just changed that.
    private func reload(_ pageID: UUID, with mode: BrowserPageReloadMode) {
        guard let page = page(pageID) else { return }
        guard pages.contentBlocking.isBehind(browser.core.state) else { return page.performReload(mode) }
        Task { [pages] in
            await pages.reconcileContentBlocking()
            page.performReload(mode)
        }
    }

    func stopHostPage(_ value: StopHostPage) {
        page(value.pageID)?.stopLoading()
    }

    /// Shows the zoom the core chose, and undoes a pinch once that is the
    /// default again: a pinch lives in the engine's view, apart from the
    /// page's zoom.
    func applyPageZoom(_ value: ApplyPageZoom) {
        guard let page = page(value.pageID) else { return }
        let zoom = CGFloat(value.factor)
        if page.zoomSession.isDefault(zoom) { _ = page.enginePage.resetPageScale() }
        page.zoomSession.showChosen(zoom)
        show(.pageZoom(zoom.pageZoomPercentage))
    }

    func toggleReaderMode(_ value: ToggleReaderMode) {
        page(value.pageID)?.toggleReaderMode()
    }

    func startElementBlocking(_ value: StartElementBlocking) {
        guard let page = page(value.pageID) else { return }
        Task { await page.pickElementToBlock(fromContextMenu: value.fromContextMenu) }
    }

    /// Says why the core refused what the person asked. A save that failed
    /// shows as any failed save does, and a link's refused route is announced
    /// on its own, wherever it came from.
    func showRejectionNotice(_ value: ShowRejectionNotice) {
        guard value.rejection.saveFailed == nil, value.rejection.linkRouteUnavailable == nil else { return }
        show(BrowserNotice(message: value.rejection.placementExplanation, systemImage: "exclamationmark.triangle"))
    }

    func showSiteDataNotice(_ value: ShowSiteDataNotice) {
        show(.siteData(value.category, cleared: value.cleared))
    }
}

// MARK: - Actions - Links

extension ApplePlatformActionPerformer {
    func copyLinkURLs(_ value: CopyLinkUrls) {
        if value.copy() { show(.urlCopied) }
    }

    /// Opens a link of a tab's page in Peek over it.
    func openLinkInPeek(_ value: OpenLinkInPeek) {
        guard let page = page(value.pageID), let context = page.linkNavigationContext, let url = URL(string: value.url)
        else { return }
        page.openPeek(
            BrowserPeekRequest(
                url: url, sourceTabID: context.tabID, sourceTitle: context.title, spaceAssignment: context.assignment))
    }

    func copyLinkMarkdown(_ value: CopyLinkMarkdown) {
        if BrowserPageLinkClipboard.copyMarkdown(value.copiedLink) { show(.urlCopied) }
    }
}

// MARK: - Actions - Downloads

extension ApplePlatformActionPerformer {
    func beginDownloadSaveToFiles(_ value: BeginDownloadSaveToFiles) { openDownload(value.downloadID, in: .files) }
    func beginDownloadShare(_ value: BeginDownloadShare) { openDownload(value.downloadID, in: .share) }
    func openDownloadFile(_ value: OpenDownloadFile) { openDownload(value.downloadID, in: .open) }
    func revealDownloadInFolder(_ value: RevealDownloadInFolder) { openDownload(value.downloadID, in: .revealInFinder) }
    func showDownloadPreview(_ value: ShowDownloadPreview) { openDownload(value.downloadID, in: .quickLook) }
}

// MARK: - Actions - Picking

extension ApplePlatformActionPerformer {
    /// Starts picking in the Space the window shows, by tapping its rows.
    func beginSidebarPicking(_ value: BeginSidebarPicking) {
        guard browser.selectedSpaceID == value.spaceID else { return }
        BrowserSidebarPicks.begin(in: browser)
    }
}

// MARK: - Actions - What a menu's own row does

// The sidebar's menus show a name for editing, a picker or a question on the
// very row they opened from, which only that row can: see
// `BrowserSidebarMenuTurn`.
extension ApplePlatformActionPerformer {
    func addFolderToSidebarSelection(_ value: AddFolderToSidebarSelection) {}
    func addTabToSidebarSelection(_ value: AddTabToSidebarSelection) {}
    func beginFolderRename(_ value: BeginFolderRename) {}
    func beginSavedAddressEdit(_ value: BeginSavedAddressEdit) {}
    func beginSplitGroupRename(_ value: BeginSplitGroupRename) {}
    func beginTabRename(_ value: BeginTabRename) {}
    func confirmDeleteFolder(_ value: ConfirmDeleteFolder) {}
    func pickFolderColor(_ value: PickFolderColor) {}
    func pickFolderIcon(_ value: PickFolderIcon) {}
    func pickSplitGroupColor(_ value: PickSplitGroupColor) {}
    func pickSplitGroupIcon(_ value: PickSplitGroupIcon) {}
    func pickTabIcon(_ value: PickTabIcon) {}
    func refreshHostPageIcon(_ value: RefreshHostPageIcon) {}
    func selectAllSidebarItems(_ value: SelectAllSidebarItems) {}
    func stopHostTabSharing(_ value: StopHostTabSharing) {}
    /// `BrowserSpaceHeaderActionsMenu` does these on the sidebar it is in.
    func showPasswords(_ value: ShowPasswords) {}
    func tidyOpenTabs(_ value: TidyOpenTabs) {}
    /// `BrowserSidebarBackgroundInteractionView` does these on the sidebar it is
    /// in.
    func beginSpaceRename(_ value: BeginSpaceRename) {}
    func openSpaceAppearance(_ value: OpenSpaceAppearance) {}
    /// `BrowserSpaceMenuFollower` does these on the Settings page it is in.
    func beginSpaceLockRemoval(_ value: BeginSpaceLockRemoval) {}
    func confirmDeleteSpace(_ value: ConfirmDeleteSpace) {}
    func confirmDeleteSpaceWithSubSpaces(_ value: ConfirmDeleteSpaceWithSubSpaces) {}
    func confirmJoinSpaceGroup(_ value: ConfirmJoinSpaceGroup) {}
    func confirmSeparateSpace(_ value: ConfirmSeparateSpace) {}
    func showArtworkCredits(_ value: ShowArtworkCredits) {}
    /// `BrowserLibraryRowMenu` filters the list it is in.
    func chooseUtilityFilter(_ value: ChooseUtilityFilter) {}
}

// MARK: - Actions - What the window's own parts follow

// The window's store, its pages and its sidebar each follow what they hold,
// whether or not a performer follows the window, as a preview's have none.
extension ApplePlatformActionPerformer {
    /// `BrowserDownloadNotices` says it, once for the application.
    func announceFinishedDownload(_ value: AnnounceFinishedDownload) {}
    /// `BrowserStore.followSelectionActions` holds the selection.
    func clearSidebarSelection(_ value: ClearSidebarSelection) {}
    func reselectSidebarItems(_ value: ReselectSidebarItems) {}
    /// The window's root model keeps the Undo it offers.
    func offerClearUndo(_ value: OfferClearUndo) {}
    /// `BrowserSidebarInteractionState` scrolls to the row.
    func revealSidebarTab(_ value: RevealSidebarTab) {}
}

// MARK: - Actions - Platform-specific requests

// Only a platform that offers a request supplies its implementation. Keep
// every exception explicit so a new request still needs a decision here or
// in each performer, and an unsupported delivery fails in a debug build.
extension ApplePlatformActionPerformer {
    func addPageToHomeScreen(_ value: AddPageToHomeScreen) { neverAsked(value) }
    func checkForUpdates(_ value: CheckForUpdates) { neverAsked(value) }
    func closeExtensionSidePanel(_ value: CloseExtensionSidePanel) { neverAsked(value) }
    func closePrivateBrowsing(_ value: ClosePrivateBrowsing) { neverAsked(value) }
    func closeSidebarSelection(_ value: CloseSidebarSelection) { neverAsked(value) }
    func confirmRemoveExtension(_ value: ConfirmRemoveExtension) { neverAsked(value) }
    func copyFullPageCapture(_ value: CopyFullPageCapture) { neverAsked(value) }
    func hideCompactToolbar(_ value: HideCompactToolbar) { neverAsked(value) }
    func openBlankWindow(_ value: OpenBlankWindow) { neverAsked(value) }
    func openExtensionSidePanel(_ value: OpenExtensionSidePanel) { neverAsked(value) }
    func openGettingStarted(_ value: OpenGettingStarted) { neverAsked(value) }
    func openNextExtension(_ value: OpenNextExtension) { neverAsked(value) }
    func openWebLink(_ value: OpenWebLink) { neverAsked(value) }
    func performStandardMenuAction(_ value: PerformStandardMenuAction) { neverAsked(value) }
    func presentExtensions(_ value: PresentExtensions) { neverAsked(value) }
    func presentLayoutEditor(_ value: PresentLayoutEditor) { neverAsked(value) }
    func presentSamplePeek(_ value: PresentSamplePeek) { neverAsked(value) }
    func presentSetup(_ value: PresentSetup) { neverAsked(value) }
    func promotePeekToSpace(_ value: PromotePeekToSpace) { neverAsked(value) }
    func refreshExtensionActions(_ value: RefreshExtensionActions) { neverAsked(value) }
    func savePortraitCapture(_ value: SavePortraitCapture) { neverAsked(value) }
    func selectDeveloperViewport(_ value: SelectDeveloperViewport) { neverAsked(value) }
    func showAbout(_ value: ShowAbout) { neverAsked(value) }
    func showSpaceForShortcut(_ value: ShowSpaceForShortcut) { neverAsked(value) }
    func showWebInspector(_ value: ShowWebInspector) { neverAsked(value) }
    func showWebInspectorPanel(_ value: ShowWebInspectorPanel) { neverAsked(value) }
    func toggleDeveloperToolbar(_ value: ToggleDeveloperToolbar) { neverAsked(value) }
    func togglePageCapture(_ value: TogglePageCapture) { neverAsked(value) }
    func togglePageOnly(_ value: TogglePageOnly) { neverAsked(value) }
    func translateHostPage(_ value: TranslateHostPage) { neverAsked(value) }
    func verifySpaceProtection(_ value: VerifySpaceProtection) { neverAsked(value) }
}
