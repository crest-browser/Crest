import SwiftUI

/// What every piece of a customized layout draws from: the window, its
/// sidebar's context, and the window's buttons.
struct BrowserLayoutPieceContext {
    // MARK: - Types

    /// The page of a Space that pieces stand on among the Space's own.
    struct SpacePage {
        let space: SpaceModel
        /// Whether the window shows the Space, rather than one beside it
        /// that a swipe slides in.
        let isShown: Bool
    }

    // MARK: - Variables

    let model: BrowserRootModel
    let sidebar: BrowserSidebarContext
    private(set) var plan: BrowserLayoutPlan
    let windowControls: BrowserWindowControlsAnchor
    let commandSurfaceNamespace: Namespace.ID
    let libraryFlyout: BrowserSidebarLibraryFlyoutPresentation
    /// Whether the region's Space Selector stands open.
    let spaceSelector: BrowserLayoutPlatePresentation
    /// Whether the region's Extensions list stands open.
    let extensionsList: BrowserLayoutPlatePresentation
    /// The editor the pieces are edited in, or nil outside it.
    private(set) var editor: BrowserLayoutEditorContext?
    /// Whether the pieces are drawn in the layout editor, where they stand
    /// for the controls rather than act.
    private(set) var isInEditor = false
    /// The Space's page the pieces stand on, which the pager slides whole, or
    /// nil where they stand in the window's own chrome.
    private(set) var spacePage: SpacePage?

    // MARK: - Actions - Editing

    /// The context with every piece editable in `editor`.
    func editing(_ editor: BrowserLayoutEditorContext?) -> Self {
        var context = self
        context.editor = editor
        context.isInEditor = true
        return context
    }

    /// The context as `plan` places the pieces, where a piece stands in a
    /// layout the editor drafts.
    func planned(_ plan: BrowserLayoutPlan) -> Self {
        var context = self
        context.plan = plan
        return context
    }

    // MARK: - Actions - The Space the Pieces Show

    /// The context of pieces that stand on `page`.
    func standing(on page: SpacePage) -> Self {
        var context = self
        context.spacePage = page
        return context
    }

    /// The Space the pieces show: the one whose page they stand on, or the
    /// one the window shows.
    @MainActor var space: SpaceModel? { spacePage?.space ?? model.browser.shownSpace }

    /// Whether the pieces stand on the page of a Space the window doesn't
    /// show. They draw as they do once it shows the Space, so nothing changes
    /// as the page lands, and leave what only one control in the window may
    /// hold to the shown page's.
    var isBeside: Bool { spacePage?.isShown == false }

    /// The Space swipe the pieces page with. None in the editor, or on a
    /// Space's page, which carries its pieces along.
    @MainActor var swipe: BrowserLayoutSpaceSwipe? {
        isInEditor || spacePage != nil ? nil : model.layoutSwipe
    }

    /// Whether the Space the pieces show is locked, so nothing of its
    /// browsing shows.
    @MainActor var isSpaceLocked: Bool {
        guard let space else { return false }
        return sidebar.spaceAccess.isLocked(space)
    }

    /// The page `space` shows, which its extensions run on.
    @MainActor func page(shownIn space: SpaceModel) -> BrowserPage? {
        guard let tabID = model.browser.selectedTabID(in: space.id) else { return nil }
        return model.pages.activePage(
            matching: BrowserTabRuntimeAssignment(tabID: tabID, spaceID: space.id, profileID: space.profileID))
    }

    /// Whether the window shows a site's page once it shows the Space, rather
    /// than a Start Page.
    @MainActor var showsSite: Bool {
        guard let space, !isSpaceLocked, !model.pages.requiresStartPageOnEntry(to: space) else { return false }
        return model.browser.focusedCard(in: space)?.url?.isEmpty == false
    }

    /// How many extensions the Space has pinned, a cell each, and none while
    /// it is locked.
    @MainActor var extensionPins: Int {
        guard let space, !isSpaceLocked else { return 0 }
        return BrowserEngineLayoutExtensions.pinCount(in: space, page: page(shownIn: space), browser: model.browser)
    }

    /// What Back, Forward and Reload act on in the window.
    @MainActor var navigationPort: BrowserSidebarNavigationPort {
        BrowserSidebarNavigationPort(
            pages: model.pages, browser: model.browser,
            showHistory: { [model] in model.chrome.presentUtility(.history) })
    }

    /// How large those buttons draw.
    var navigationMetrics: BrowserSidebarNavigationControlMetrics {
        BrowserInteractionCapabilities().navigationControlMetrics
    }

    /// How wide the menu beside Reload stands: none unless the shown page is
    /// a local one, whose reload offers a menu.
    @MainActor var reloadMenuWidth: CGFloat {
        guard !isInEditor, navigationPort.activeURL()?.isLocalDevelopmentAddress == true else { return 0 }
        return navigationMetrics.reloadMenuControlSize.width
    }

    /// The widget in front of the deck of `runtime`, which a piece of `kind`
    /// shows across a bar or down a rail, and which a private window never
    /// shows.
    @MainActor func frontWidget(
        of kind: LayoutPieceKind, in runtime: BrowserSidebarWidgetRuntime?
    ) -> BrowserSidebarWidgetInstance? {
        guard kind.isConditional, !model.browser.isPrivateBrowsing, let runtime else { return nil }
        let instances = runtime.instances(capabilities: BrowserSidebarWidgetTabs.capabilities)
        return instances.first { $0.id == runtime.carouselSelection } ?? instances.first
    }

    /// The context for a piece lifted off the layout, which draws as it
    /// stands in the editor but is not itself editable.
    var lifted: Self {
        var context = self
        context.editor = nil
        context.isInEditor = true
        return context
    }
}
