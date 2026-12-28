import SwiftUI

extension MobileBrowserRootModel {
    func commandContext(
        transientBrowsing: BrowserTransientBrowsingCoordinator,
        layoutDirection: LayoutDirection,
        usesPageToolbars: Bool,
        togglePrivateBrowsing: @escaping () -> Void,
        openInPrivateBrowsing: @escaping (URL) -> Void,
        openNewTab: @escaping () -> Void,
        openLocation: @escaping () -> Void,
        prepareForSelectionSynchronization: @escaping () -> Void,
        prepareForSpaceSwitch: @escaping () -> Void,
        toggleSidebar: @escaping () -> Void,
        presentHistory: @escaping () -> Void,
        presentArchive: @escaping () -> Void,
        presentDownloads: @escaping () -> Void
    ) -> MobileBrowserCommandContext {
        let preparation = MobileCommandPreparation(
            forTab: prepareForSelectionSynchronization, forSpace: prepareForSpaceSwitch)
        let showsNothingOverTab =
            transientBrowsing.peekRequest == nil && transientBrowsing.quickWindowRequest == nil
        let pageActions = selectedPageActions
        let contentBlockingAction = pageActions.map {
            MobileContentBlockingAction(browser: browser, pages: $0)
        }
        let blockedElements = pageActions.map {
            BrowserBlockedElements(
                core: browser.core, pageURL: $0.activePage?.live.documentURL,
                engine: $0.activePage?.corePage.state?.engine)
        }
        return MobileBrowserCommandContext(
            isPrivateBrowsing: browser.isPrivateBrowsing,
            canGoBack: pageActions?.canGoBack == true,
            canGoForward: pageActions?.canGoForward == true,
            hasSelectedTab: browser.shownTab != nil,
            hasActivePage: pageActions?.isAvailable == true,
            showsSite: pageActions?.activeURL?.host()?.isEmpty == false,
            isLoading: pageActions?.activePage?.live.isLoading == true,
            canDismissSelectedTab: showsNothingOverTab && closesShownTab,
            showsNothingOverTab: showsNothingOverTab,
            canCollapseAllFolders: browser.canCollapseShownSpaceFolders(accessController: spaceAccess),
            numberedSelections: browser.core.numberedSelections(windowID: browser.windowID),
            isOffered: { [state = browser.core.state] in $0.isOffered(in: state) },
            isAllowed: { [browser] in browser.allows($0) },
            opensPageFromTabViewer: navigation.defersPageActivation,
            readerModeActionTitle: pageActions?.readerModeActionTitle ?? "Show Reader",
            canToggleReaderMode: pageActions?.readerModeState.canToggle == true,
            canToggleTranslationToolbar: usesPageToolbars && pageActions?.isAvailable == true
                && pageActions?.readerModeState.isActive != true,
            isTranslationToolbarVisible: pageActions?.activePage?.translation.showsToolbar == true,
            contentBlockingActionTitle: contentBlockingAction?.title ?? "Turn Off Blocking on This Site",
            openNewTab: openNewTab,
            togglePrivateBrowsing: togglePrivateBrowsing,
            openLocation: openLocation,
            reloadOrStop: { pageActions?.reloadOrStop() },
            stopLoading: { pageActions?.stopLoading() },
            reloadFromOrigin: { pageActions?.reloadFromOrigin() },
            toggleSelectedTabPinned: {
                self.toggleSelectedTabPinned(beforeSynchronization: prepareForSelectionSynchronization)
            },
            canMoveFocusedSplitCard: { side in
                self.canMoveFocusedSplitCard(by: side.memberOffset(layoutDirection: layoutDirection))
            },
            runInCore: { command, followUp in
                self.run(
                    command, on: command.actsOnPage ? pageActions?.activePage : nil, then: followUp,
                    preparation: preparation, layoutDirection: layoutDirection)
            },
            toggleReaderMode: { pageActions?.toggleReaderMode() },
            setTranslationToolbarVisible: { visible in
                guard usesPageToolbars, pageActions?.readerModeState.isActive != true else { return }
                pageActions?.activePage?.translation.setToolbarVisible(visible)
            },
            toggleContentBlocking: {
                guard let contentBlockingAction else { return }
                _ = await contentBlockingAction.perform()
            },
            pickElementToBlock: {
                guard let page = pageActions?.activePage else { return }
                Task { await page.pickElementToBlock() }
            },
            hasBlockedElements: blockedElements?.exist == true,
            showBlockedElements: {
                guard let pageActions, let blockedElements else { return }
                Task {
                    await blockedElements.show(
                        refresh: { await pageActions.reloadContentBlocking() }, reload: { pageActions.reload() })
                }
            },
            presentFind: { pageActions?.presentFind() },
            zoomIn: { pageActions?.zoomIn() },
            zoomOut: { pageActions?.zoomOut() },
            resetZoom: { pageActions?.resetZoom() },
            copyPageLink: { _ = pageActions?.copyPageLink() },
            copyPageLinkAsMarkdown: {
                _ = pageActions?.copyPageLinkAsMarkdown()
            },
            printPage: { pageActions?.printPage() },
            clearSiteData: { await pageActions?.clearSiteData($0) },
            toggleSidebar: toggleSidebar,
            presentHistory: presentHistory,
            presentArchive: presentArchive,
            presentDownloads: presentDownloads,
            copyPageTitle: { _ = pageActions?.copyPageTitle() },
            openPageInPrivateBrowsing: {
                guard let url = pageActions?.activePage?.live.documentURL, ExternalWebLink.accepts(url) else { return }
                openInPrivateBrowsing(url)
            },
            openPageInSpace: { spaceID in
                self.openPage(pageActions?.activePage?.live.documentURL, inSpace: spaceID)
            },
            openSettings: { destination in self.settings.open(at: destination) }
        )
    }

    /// Runs `command` in the core, on `page` where it acts on one, and shows
    /// what it left the window on. The core asks the window for nothing here:
    /// a command that would close a window's last tab is off, since a scene on
    /// iPhone and iPad closes itself.
    private func run(
        _ command: BrowserCommand, on page: MobileBrowserPage?, then followUp: MobileCommandFollowUp,
        preparation: MobileCommandPreparation, layoutDirection: LayoutDirection
    ) {
        // The core steps through the history it was last told of.
        page?.refreshNavigationState()
        _ = browser.perform(
            command, on: page?.corePage.id, inFront: [],
            direction: layoutDirection == .rightToLeft ? .rightToLeft : .leftToRight,
            fromKeys: false)
        followUp.run(self, preparation, command)
    }

    /// Opens `url` as a new tab in the Space `spaceID`, unlocking the Space
    /// first, and shows it there.
    func openPage(_ url: URL?, inSpace spaceID: UUID) {
        guard let url, ExternalWebLink.accepts(url), let space = browser.spaceModel(spaceID) else { return }
        Task {
            guard await spaceAccess.unlock(space) else { return }
            guard browser.openNewTab(url: url, matching: BrowserSpaceRuntimeAssignment(space: space)) != nil else {
                return
            }
            pages.selectAndNavigate(to: url.absoluteString)
            navigation.selectTab()
        }
    }

    /// Pins or unpins the tab the window shows, and tells the person why the
    /// core refused it, such as a full pinned section.
    private func toggleSelectedTabPinned(beforeSynchronization: () -> Void) {
        guard let tab = browser.shownTab else { return }
        do throws(Rejection) {
            guard try browser.togglePin(tab.id) else { return }
        } catch {
            BrowserNoticeCenter.shared.post(.failure(error.explanation))
            return
        }
        synchronizePages()
        beforeSynchronization()
        showSelectedTab()
    }

    /// Shows the Space a person picked away from the sidebar's pager.
    func selectSpace(_ spaceID: UUID, beforeSynchronization: () -> Void) {
        browser.selectSpace(spaceID)
        guard browser.selectedSpaceID == spaceID else { return }
        synchronizePages()
        beforeSynchronization()
        showSelectedSpace()
    }

    /// Whether closing the shown tab closes it, with the window left to show
    /// others.
    private var closesShownTab: Bool {
        guard let tab = browser.shownTab, let space = browser.shownSpace else { return false }
        return !browser.closingLeavesOnlyTheWindow(tab.id, in: space.id)
    }

    /// Whether the focused card has anywhere to go `offset` slots along its run.
    private func canMoveFocusedSplitCard(by offset: Int) -> Bool {
        guard let space = browser.shownSpace, let tabID = browser.selectedTabID(in: space.id) else { return false }
        return browser.canMoveSplitMember(tabID, by: offset, matching: BrowserSpaceRuntimeAssignment(space: space))
    }
}

// MARK: - Following a command

extension MobileBrowserRootModel {
    /// Hosts the pages the window's tabs show now.
    func synchronizePages() {
        pages.reconcile()
        pages.select()
    }

    /// Puts the shown tab's address in the address field.
    func synchronizeAddress() {
        address = browser.shownTab?.url ?? ""
    }

    /// Shows the shown tab's page, or the tab viewer when no tab is shown.
    func showSelectedTab() {
        synchronizeAddress()
        if browser.shownTab == nil {
            navigation.showTabViewer()
        } else {
            navigation.selectTab()
        }
    }

    /// Shows what the window shows in its Space, the Start Page included.
    func showSelectedSpace() {
        synchronizeAddress()
        navigation.selectTab()
    }
}
