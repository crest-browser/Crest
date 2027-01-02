import SwiftUI

struct BrowserWebContentView: View {
    // MARK: - Variables

    let page: BrowserPage
    let browser: BrowserStore
    let pages: BrowserPagePool
    /// A popup or Quick Window always sends page commands to its only page.
    /// In a tabbed window, the page pool chooses between the active tab and Peek.
    var isInSinglePageWindow = false
    /// Which Spaces are locked. A browser window's page, or its Peek's, passes
    /// it to show what another of the window's pages asks to share.
    var spaceAccess: BrowserSpaceAccessController? = nil

    @Environment(\.browserWebFocusRestorationGate)
    private var browserFocusRestorationGate
    @Environment(\.browserWebFocusWindow) private var focusWindow

    var body: some View {
        VStack(spacing: 0) {

            GeometryReader { geometry in
                let layout = BrowserDeveloperViewportLayout(
                    viewport: page.developerViewport,
                    available: geometry.size
                )
                BrowserWebPageSurface(
                    page: page,
                    browser: browser,
                    pagePresentation: pagePresentation,
                    isPageActive: isPageActive,
                    focusRestorationGate: focusRestorationGate,
                    tabPlacement: { pages.shareTabPlacement(ofPage: $0, from: page) },
                    offersPage: { pages.offersToShare($0, from: page) },
                    goToSharingCounterpart: sharingCounterpartActivation,
                    offScreenShareRequest: offScreenShareRequest
                )
                .frame(width: layout.contentSize.width, height: layout.contentSize.height)
                .scaleEffect(layout.scale)
                .frame(width: geometry.size.width, height: geometry.size.height)
                .clipped()
            }
        }
        .modifier(
            BrowserPageToolbarHost {
                if isShownPage, !page.readerModeState.isActive, page.translation.showsToolbar {
                    BrowserTranslationToolbar(translation: page.translation)
                }
                if page.isDeveloperModeEnabled {
                    BrowserDeveloperToolbar(
                        page: page, browser: browser, pages: pages,
                        permissionCenter: pages.permissionCenter,
                        windowID: isInSinglePageWindow ? nil : browser.windowID
                    )
                }
            }
        )
        .modifier(
            BrowserTranslationHost(
                translation: page.translation, page: page,
                isActive: isShownPage,
                isLoading: page.live.isLoading,
                isReaderActive: page.readerModeState.isActive
            )
        )
        .transformEnvironment(\.commandKeysActHere) { [isPageActive] actHere in
            if !isPageActive { actHere = false }
        }
    }

    /// Whether the window's page commands act on this page.
    private var isPageActive: Bool { isInSinglePageWindow || pages.commandPage === page }

    /// Shows the tab at the other end of the page's tab sharing, as clicking
    /// it in the sidebar does, when Crest knows it.
    private var sharingCounterpartActivation: (() -> Void)? {
        guard let tabID = pages.tabSharingCounterpart(of: page) else { return nil }
        let browser = browser
        let pages = pages
        return {
            // Select the tab before presenting its page.
            browser.selectTab(tabID)
            pages.select()
        }
    }

    private var focusRestorationGate: BrowserWebFocusRestorationGate {
        BrowserWebFocusRestorationGate(
            browserChromeOwnsFocus:
                browserFocusRestorationGate.browserChromeOwnsFocus
                || focusWindow?.chromeOwnsFocus == true,
            pageChromeOwnsFocus:
                page.isFindPresented
                || page.credentialFillRequest != nil
                || page.credentialSaveCandidate != nil
                || page.autofillSaveCandidate != nil
                || page.isRegionCapturePresented
                || page.shareSourceOffer != nil
                || showsOffScreenShareRequest
                || page.live.failure != nil
                || page.webContentFailureMessage != nil
        )
    }

    /// Only the tabbed window can present a sharing request from a background tab.
    private var showsOffScreenShareRequest: Bool {
        !isInSinglePageWindow && spaceAccess != nil && pages.commandPage === page
            && pages.offScreenShareRequest != nil
    }

    private var offScreenShareRequest: BrowserOffScreenShareRequest? {
        guard showsOffScreenShareRequest, let spaceAccess else { return nil }
        return BrowserOffScreenShareRequest(pages: pages, spaceAccess: spaceAccess)
    }

    private var pagePresentation: PagePresentation {
        .of(.webPage, page: page)
    }

    /// Translation follows the active tab or the only page in a single-page window.
    private var isShownPage: Bool {
        if isInSinglePageWindow { return true }
        guard pages.activePage === page, let space = browser.shownSpace else { return false }
        return space.id == page.spaceID && space.profileID == page.profileID
    }
}
