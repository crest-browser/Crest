import SwiftUI

/// What every piece of a customized layout draws from: the window, its
/// sidebar's context, and the window's buttons.
struct BrowserLayoutPieceContext {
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

    /// Whether the shown Space is locked, so nothing of its browsing shows.
    @MainActor var isShownSpaceLocked: Bool {
        guard let space = model.browser.shownSpace else { return false }
        return sidebar.spaceAccess.isLocked(space)
    }

    /// The page `space` shows, which its extensions run on.
    @MainActor func page(shownIn space: SpaceModel) -> BrowserPage? {
        guard let tabID = model.browser.selectedTabID(in: space.id) else { return nil }
        return model.pages.activePage(
            matching: BrowserTabRuntimeAssignment(tabID: tabID, spaceID: space.id, profileID: space.profileID))
    }

    /// How many extensions the shown Space has pinned, a cell each, and none
    /// while it is locked.
    @MainActor var shownExtensionPins: Int {
        guard let space = model.browser.shownSpace, !isShownSpaceLocked else { return 0 }
        return BrowserEngineLayoutExtensions.pinCount(in: space, page: page(shownIn: space), browser: model.browser)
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
