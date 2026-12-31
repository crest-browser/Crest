import SwiftUI
import UIKit

/// Does in a window of an iPhone or iPad what the core asks of it. What the
/// app does while it has no window in front, `MobileApplicationActionPerformer`
/// says instead.
@MainActor
class MobileActionPerformer: ApplePlatformActionPerformer {
    // MARK: - Variables

    let browser: BrowserStore
    let pages: MobileBrowserPageStore
    /// The window's views, whose own state holds its palette, its lists and
    /// the address field, while they are on screen.
    private var content: MobileBrowserRootContent?
    /// Where the button that asked lies in the window, which a sheet it opens
    /// points at.
    private var origin: CGRect?
    /// Whether what the core asked last already shows what the window goes to,
    /// so nothing brings the shown tab forward over it.
    private var presentedItself = false

    var shownPage: MobileBrowserPage? { content?.model.selectedPage }

    // MARK: - Initializers

    init(browser: BrowserStore, pages: MobileBrowserPageStore) {
        self.browser = browser
        self.pages = pages
    }

    // MARK: - Actions - Answering

    /// Works in the window `content` draws from now on.
    func work(in content: MobileBrowserRootContent) {
        self.content = content
    }

    /// Lets go of the window's views once they are gone.
    func leave() {
        content = nil
    }

    /// Runs `command`, whose requests open from `origin`, in the window
    /// `content` draws, and answers whether one of them showed what the window
    /// goes to itself.
    func answering(in content: MobileBrowserRootContent, from origin: CGRect?, _ command: () -> Void) -> Bool {
        work(in: content)
        self.origin = origin
        presentedItself = false
        defer { self.origin = nil }
        command()
        return presentedItself
    }

    // MARK: - Actions - Windows

    func openNormalWindow(_ value: OpenNormalWindow) {
        content?.openWindow(value: MobileWindowRequest())
    }

    /// Links to another Space open in a tab there on an iPhone or iPad.
    func presentQuickWindow(_ url: URL?, in space: SpaceModel) {
        if let url { content?.model.openPage(url, in: space) }
    }

    func beginPrivateBrowsing() {
        content?.togglePrivateBrowsing()
    }

    func openPrivately(_ url: URL) {
        guard ExternalWebLink.accepts(url) else { return }
        content?.openInPrivateBrowsing?(url)
    }

    func closePrivateBrowsing(_ value: ClosePrivateBrowsing) {
        content?.closePrivateBrowsing()
    }

    func closeHostWindow(_ value: CloseHostWindow) {
        guard let session = content?.windowAnchor?.window?.windowScene?.session else { return }
        UIApplication.shared.requestSceneSessionDestruction(session, options: nil)
    }

    // MARK: - Actions - Palette

    func openNewTabPalette(_ value: OpenNewTabPalette) {
        presentedItself = true
        content?.beginNewTab()
    }

    func openLocationPalette(_ value: OpenLocationPalette) {
        presentedItself = true
        content?.openLocation()
    }

    func dismissPalette(_ value: DismissPalette) {
        content?.dismissCommandPalette()
    }

    func chooseLocalDocuments(in assignment: BrowserSpaceRuntimeAssignment, format: BrowserPageArchiveFormat) {
        let picker = MobileLocalFilePickerController(contentTypes: format.openableContentTypes) { [weak self] urls in
            guard let self, browser.openLocalDocuments(urls, in: assignment) else { return }
            content?.model.activateSelectedTab()
        }
        pages.dialogPresenter.present(picker, from: origin, fallback: {})
    }

    // MARK: - Actions - In front of the tab

    /// Closes the Quick Window over the page, or else the shown tab's Peek.
    func closePeek(_ value: ClosePeek) {
        guard let transientBrowsing = content?.transientBrowsing else { return }
        if transientBrowsing.quickWindowRequest != nil {
            transientBrowsing.dismissQuickWindow()
        } else if let peek = transientBrowsing.peekRequests.last(where: { $0.isSelected(in: browser) }) {
            transientBrowsing.dismissPeek(peek)
        }
    }

    // MARK: - Actions - Chrome

    func toggleSidebar(_ value: ToggleSidebar) {
        content?.toggleSidebar()
    }

    func setLibraryView(_ value: SetLibraryView) {
        guard let content else { return }
        if value.isOpen {
            content.presentation.presentList(value.surface, in: content)
        } else if content.presentedListSheet != nil {
            content.presentedListSheet = nil
        } else {
            content.navigation.utilityPresentation.dismiss()
        }
    }

    func presentUtility(_ value: PresentUtility) {
        guard let content else { return }
        content.presentation.presentList(value.surface, in: content)
    }

    func hideCompactToolbar(_ value: HideCompactToolbar) {
        content?.navigation.hideCompactToolbar()
    }

    func openSettings(_ value: OpenSettings) {
        presentedItself = true
        content?.model.openSettings()
    }

    // MARK: - Actions - Library

    func selectRestoredTab(_ tabID: UUID) {
        content?.selectTab(tabID)
    }

    func openDownload(_ id: UUID, in destination: DownloadDestination) {
        pages.openDownload(id, in: destination)
    }

    // MARK: - Actions - Page

    func reloadShownTab() {
        content?.model.activateSelectedTab()
    }

    func presentReturnedTab() {
        guard let content else { return }
        content.showSelectedTab()
        presentedItself = true
    }

    func shareHostPage(_ value: ShareHostPage) {
        page(value.pageID)?.sharePage(from: origin)
    }

    func addPageToHomeScreen(_ value: AddPageToHomeScreen) {
        page(value.pageID)?.addToHomeScreen(from: origin)
    }

    // MARK: - Actions - Site Controls

    func presentSiteControls(_ destination: SiteControlsPage?, for page: MobileBrowserPage) {
        content?.presentedSiteControls = MobileSiteControlsRequest(page: page, destination: destination)
    }

    // MARK: - Actions - Clipboard and notices

    func copyPlainText(_ value: CopyPlainText) {
        UIPasteboard.general.string = value.text
        show(.copied)
    }

    func show(_ notice: BrowserNotice) {
        pages.notices.show(notice)
    }
}
