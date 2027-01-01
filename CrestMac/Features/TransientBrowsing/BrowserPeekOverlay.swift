import SwiftUI

struct BrowserPeekOverlay: View {
    // MARK: - Variables

    let reservedLeadingWidth: CGFloat
    let layoutDirection: LayoutDirection
    let spaceAccess: BrowserSpaceAccessController
    let frameInsets: EdgeInsets
    /// How far down a top bar that hides comes out over the page, which the
    /// card stands clear of.
    let reservedTopHeight: CGFloat
    let shownSidebarRowFrame: (UUID, BrowserSpaceRuntimeAssignment) -> CGRect?
    @State private var model: BrowserPeekModel

    /// Whether the Peek's Space is locked, which takes its page back.
    private var isLocked: Bool { model.spaceModel?.isLocked == true }

    // MARK: - Initializers

    init(
        request: BrowserPeekRequest,
        window: BrowserTransientWindow,
        browser: BrowserStore,
        pages: BrowserPagePool,
        coordinator: BrowserTransientBrowsingCoordinator,
        reservedLeadingWidth: CGFloat,
        layoutDirection: LayoutDirection,
        spaceAccess: BrowserSpaceAccessController,
        frameInsets: EdgeInsets,
        reservedTopHeight: CGFloat = 0,
        shownSidebarRowFrame: @escaping (UUID, BrowserSpaceRuntimeAssignment) -> CGRect?
    ) {
        self.reservedLeadingWidth = reservedLeadingWidth
        self.layoutDirection = layoutDirection
        self.spaceAccess = spaceAccess
        self.frameInsets = frameInsets
        self.reservedTopHeight = reservedTopHeight
        self.shownSidebarRowFrame = shownSidebarRowFrame
        _model = State(
            initialValue: BrowserPeekModel(
                request: request,
                window: window,
                browser: browser,
                pages: pages,
                spaceAccess: spaceAccess,
                coordinator: coordinator
            )
        )
    }

    // MARK: - Actions - Drawing

    var body: some View {
        BrowserTransientOverlayContent(
            space: model.spaceModel,
            browser: model.browser,
            spaceAccess: spaceAccess,
            selectSpace: model.selectLockedSpace
        ) {
            BrowserPeekUnlockedContent(
                model: model,
                reservedLeadingWidth: reservedLeadingWidth,
                layoutDirection: layoutDirection,
                frameInsets: frameInsets,
                reservedTopHeight: reservedTopHeight,
                shownSidebarRowFrame: shownSidebarRowFrame
            )
        }
        .onChange(of: isLocked, initial: true) { _, isLocked in
            if isLocked { model.window.unload() }
        }
    }
}
