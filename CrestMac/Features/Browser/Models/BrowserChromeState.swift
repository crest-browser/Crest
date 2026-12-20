import AppKit
import Observation
import SwiftUI

// MARK: - Types

/// A page of Site Controls a command asked to show for one page.
struct BrowserSiteControlsRequest: Equatable {
    /// The page whose Site Controls open.
    let page: ObjectIdentifier
    let destination: SiteControlsPage
    /// Tells two requests for the same page apart, so asking again opens it
    /// again.
    let id = UUID()
}

@Observable
@MainActor
final class BrowserChromeState {
    // MARK: - Variables

    let utilityPresentation = BrowserUtilityPresentationState()
    /// The notice this window shows at its top.
    let notices = BrowserNotices()
    /// The window's Space pager, which slides to a Space a command chooses
    /// before the window selects it, as it does for one clicked.
    let spacePagerPresentation = SpacePagerPresentation()
    var columnVisibility: NavigationSplitViewVisibility {
        get { observed(\.columnVisibilityStorage, as: \.columnVisibility) }
        set { publish(newValue, into: \.columnVisibilityStorage, as: \.columnVisibility) }
    }
    @ObservationIgnored private var columnVisibilityStorage: NavigationSplitViewVisibility
    /// Whether the undocked sidebar is floating over the page, as it does while
    /// the pointer rests at the window's edge.
    var isFloatingSidebarPresented: Bool {
        get { observed(\.isFloatingSidebarPresentedStorage, as: \.isFloatingSidebarPresented) }
        set { publish(newValue, into: \.isFloatingSidebarPresentedStorage, as: \.isFloatingSidebarPresented) }
    }
    @ObservationIgnored private var isFloatingSidebarPresentedStorage = false
    /// Whether a page shows alone in full screen with the sidebar hover area
    /// still live, where a docked sidebar gives way to the edge reveal.
    var revealsSidebarOverFullscreenPage: Bool {
        get { observed(\.revealsSidebarOverFullscreenPageStorage, as: \.revealsSidebarOverFullscreenPage) }
        set {
            publish(newValue, into: \.revealsSidebarOverFullscreenPageStorage, as: \.revealsSidebarOverFullscreenPage)
        }
    }
    @ObservationIgnored private var revealsSidebarOverFullscreenPageStorage = false
    private(set) var commandPaletteMode: BrowserCommandPaletteMode? {
        get { observed(\.commandPaletteModeStorage, as: \.commandPaletteMode) }
        set { publish(newValue, into: \.commandPaletteModeStorage, as: \.commandPaletteMode) }
    }
    @ObservationIgnored private var commandPaletteModeStorage: BrowserCommandPaletteMode?
    private(set) var addressFocusRequest = 0
    /// The page of Site Controls a command asked to show, such as Show QR
    /// Code, which the Site Controls of the page it names open on.
    private(set) var siteControlsRequest: BrowserSiteControlsRequest?
    private(set) var startPageFocusRequest = 0
    /// Counts the Space changes a shortcut made, so the window can show its
    /// hidden sidebar for a moment after each one.
    private(set) var spaceShortcutSidebarRequest = 0
    /// The recent tabs a held Most Recent Tab shortcut shows over the window,
    /// or nil while none shows.
    var recentTabs: RecentTabSwitcherModel? {
        get { observed(\.recentTabsStorage, as: \.recentTabs) }
        set {
            guard recentTabsStorage !== newValue else { return }
            recentTabsStorage = newValue
            withMutation(keyPath: \.recentTabs) {}
        }
    }
    @ObservationIgnored private var recentTabsStorage: RecentTabSwitcherModel?
    /// The layout editor laid over the window while it is open, or nil.
    private(set) var layoutEditor: BrowserLayoutEditorSession? {
        get { observed(\.layoutEditorStorage, as: \.layoutEditor) }
        set {
            guard layoutEditorStorage !== newValue else { return }
            layoutEditorStorage = newValue
            withMutation(keyPath: \.layoutEditor) {}
        }
    }
    @ObservationIgnored private var layoutEditorStorage: BrowserLayoutEditorSession?
    /// Whether the Library's flyout from a customized layout's bar stands
    /// over the page, so the bars take the presses there. Read at each hit.
    @ObservationIgnored var isBarFlyoutShown = false
    /// Which side of a customized layout has a list out over the page.
    @ObservationIgnored let sideFlyouts = BrowserShellStageSideFlyouts()
    /// Whether anything of a customized layout's stands over the page and
    /// takes the presses there. Read at each hit.
    var isLayoutFlyoutShown: Bool { isBarFlyoutShown || sideFlyouts.isShown }
    /// Whether a customized layout's top bar that hides until pointed at
    /// shows, because the pointer reached it.
    var revealsTopBar: Bool {
        get { observed(\.revealsTopBarStorage, as: \.revealsTopBar) }
        set { publish(newValue, into: \.revealsTopBarStorage, as: \.revealsTopBar) }
    }
    @ObservationIgnored private var revealsTopBarStorage = false
    /// Whether a customized layout's bottom bar that hides until pointed at
    /// shows, because the pointer reached it.
    var revealsBottomBar: Bool {
        get { observed(\.revealsBottomBarStorage, as: \.revealsBottomBar) }
        set { publish(newValue, into: \.revealsBottomBarStorage, as: \.revealsBottomBar) }
    }
    @ObservationIgnored private var revealsBottomBarStorage = false
    /// Whether a customized layout's side across from the sidebar, while
    /// it hides, shows because the pointer reached it.
    var revealsSecondarySide: Bool {
        get { observed(\.revealsSecondarySideStorage, as: \.revealsSecondarySide) }
        set { publish(newValue, into: \.revealsSecondarySideStorage, as: \.revealsSecondarySide) }
    }
    @ObservationIgnored private var revealsSecondarySideStorage = false
    /// Whether the window shows its page only: the sidebar and every side
    /// and bar of a customized layout hide until the pointer reaches them.
    private(set) var showsPageOnly: Bool {
        get { observed(\.showsPageOnlyStorage, as: \.showsPageOnly) }
        set { publish(newValue, into: \.showsPageOnlyStorage, as: \.showsPageOnly) }
    }
    @ObservationIgnored private var showsPageOnlyStorage = false
    /// Whether the sidebar was docked when the window began showing its
    /// page only, so it docks again when it ends.
    @ObservationIgnored private var pageOnlyDocksSidebar = false
    /// The edges whose one-row bar in a customized layout wraps onto a
    /// second row, as the window is too narrow for its pieces.
    var wrappedBars: Set<LayoutEdge> {
        get { observed(\.wrappedBarsStorage, as: \.wrappedBars) }
        set { publish(newValue, into: \.wrappedBarsStorage, as: \.wrappedBars) }
    }
    @ObservationIgnored private var wrappedBarsStorage: Set<LayoutEdge> = []

    var isCommandPalettePresented: Bool {
        commandPaletteMode != nil
    }

    /// Whether the palette is open to edit the shown tab's address.
    var isEditingLocation: Bool {
        guard case .editLocation = commandPaletteMode else { return false }
        return true
    }

    // MARK: - Initializers

    init(sidebarIsPresented: Bool = true) {
        columnVisibilityStorage = sidebarIsPresented ? .all : .detailOnly
    }

    // MARK: - Actions - Sidebar

    /// Hiding cancels utility presentation and pending input before an asynchronous view update can mount it.
    func hideSidebar() {
        utilityPresentation.dismiss()
        columnVisibility = .detailOnly
    }

    func showSidebar() {
        columnVisibility = .all
    }

    /// Shows the page only, hiding the sidebar and every side and bar until
    /// the pointer reaches it, or brings them back as they were.
    func togglePageOnly() {
        if showsPageOnly {
            showsPageOnly = false
            if pageOnlyDocksSidebar { showSidebar() }
            pageOnlyDocksSidebar = false
        } else {
            pageOnlyDocksSidebar = columnVisibility != .detailOnly
            showsPageOnly = true
            hideSidebar()
        }
    }

    /// Brings `surface` up in the sidebar. Every route to History, Archive and
    /// Downloads comes through here, so none can open its list in a sidebar no
    /// one can see: a hidden sidebar docks first, and one floating over the
    /// page keeps floating.
    func presentUtility(_ surface: BrowserUtilitySurface) {
        if columnVisibility == .detailOnly, !isFloatingSidebarPresented {
            showSidebar()
        }
        utilityPresentation.present(surface)
    }

    /// Utility shortcuts preserve the docked preference and toggle a floating sidebar when hidden.
    func toggleUtility(_ surface: BrowserUtilitySurface) {
        if utilityPresentation.surface == surface,
            columnVisibility != .detailOnly || isFloatingSidebarPresented
        {
            utilityPresentation.dismiss(surface)
            if columnVisibility == .detailOnly {
                isFloatingSidebarPresented = false
            }
        } else {
            if columnVisibility == .detailOnly {
                isFloatingSidebarPresented = true
            }
            presentUtility(surface)
        }
    }

    func handleWebContentInteraction() {
        guard columnVisibility != .detailOnly || !isFloatingSidebarPresented else { return }
        utilityPresentation.handleInteraction(.webContent)
    }

    // MARK: - Actions - Layout Editor

    /// Lays the layout editor over the window, editing the layout `core`
    /// keeps, or takes it away while it shows.
    func toggleLayoutEditor(with core: CrestCore) {
        if layoutEditor == nil { openLayoutEditor(with: core) } else { closeLayoutEditor() }
    }

    func openLayoutEditor(with core: CrestCore) {
        guard layoutEditor == nil else { return }
        dismissCommandPalette()
        utilityPresentation.dismiss()
        layoutEditor = BrowserLayoutEditorSession(core: core)
    }

    func closeLayoutEditor() {
        layoutEditor = nil
    }

    // MARK: - Actions - Command Palette

    func openLocation(_ address: String = "") {
        open(.editLocation(address))
    }

    /// Edits `address`, or puts the editor away when it is already showing,
    /// as pressing Open Location's keys again does.
    func toggleLocation(_ address: String) {
        if isEditingLocation {
            dismissCommandPalette()
        } else {
            openLocation(address)
        }
    }

    func presentCommandPalette() {
        open(.newTab)
    }

    /// Shows the palette in `mode`. A palette that appears holds what the
    /// person types from now on until its field takes the keyboard.
    private func open(_ mode: BrowserCommandPaletteMode) {
        if commandPaletteMode != mode { BrowserCommandPaletteTypeahead.hold(in: NSApp.keyWindow) }
        commandPaletteMode = mode
    }

    func openNewTab(isStartPageSelected: Bool) {
        // A Start Page closes the command bar into its own field below.
        if isCommandPalettePresented, !isStartPageSelected {
            dismissCommandPalette()
            return
        }
        guard isStartPageSelected else {
            presentCommandPalette()
            return
        }
        commandPaletteMode = nil
        startPageFocusRequest &+= 1
    }

    /// Asks the window to show its hidden sidebar for a moment, after a
    /// shortcut moved it to another Space.
    func requestSpaceShortcutSidebar() {
        spaceShortcutSidebarRequest &+= 1
    }

    func dismissCommandPalette() {
        BrowserCommandPaletteTypeahead.release()
        commandPaletteMode = nil
    }

    // MARK: - Actions - Site Controls

    /// Asks the Site Controls of `page` to open on `destination`.
    func requestSiteControls(_ destination: SiteControlsPage, for page: BrowserPage) {
        siteControlsRequest = BrowserSiteControlsRequest(page: ObjectIdentifier(page), destination: destination)
    }

    /// The page of Site Controls asked for `page`, which only its Site
    /// Controls take, once; nil when none was asked for it.
    func takeSiteControlsRequest(for page: BrowserPage) -> SiteControlsPage? {
        guard let request = siteControlsRequest, request.page == ObjectIdentifier(page) else { return nil }
        siteControlsRequest = nil
        return request.destination
    }

    // MARK: - Actions - Notices

    /// Shows `notice` at the top of this window, replacing any notice already
    /// there.
    func showNotice(_ notice: BrowserNotice) {
        notices.show(notice)
    }

    func showURLCopiedFeedback() {
        showNotice(.urlCopied)
    }

    func showPageZoomFeedback(_ label: String) {
        showNotice(.pageZoom(label))
    }
}

extension BrowserChromeState: BrowserStoreFirstObservable {}
