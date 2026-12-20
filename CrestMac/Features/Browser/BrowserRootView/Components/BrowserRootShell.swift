import SwiftUI

struct BrowserRootShell: View, BrowserChromeAnimating {
    // MARK: - Variables

    let model: BrowserRootModel
    let transientBrowsing: BrowserTransientBrowsingCoordinator
    let spaceSettingsPresentation: BrowserSpaceSettingsPresentationState
    let shortcuts: BrowserShortcutStore?
    @Binding var storedSidebarWidth: Double
    let commandSurfaceNamespace: Namespace.ID
    let tabPromotionNamespace: Namespace.ID

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.browserRootStylesWindow) private var stylesWindow
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var downloadFeedback = BrowserMacDownloadFeedbackState()
    @State private var windowControlsAnchor = BrowserWindowControlsAnchor()
    private var revealsSidebarInFullscreen: Bool { BrowserDeviceAppearanceStore.shared.revealsSidebarInFullScreen }

    /// The shell places the sidebar; the page frames under it read the rest.
    private var sidebarOnRight: Bool { BrowserDeviceAppearanceStore.shared.sidebarOnRight }
    private var sidebarEdge: HorizontalEdge {
        if let plan, let primary = plan.primary { return primary.edge }
        return BrowserChromeAppearance.sidebarEdge(onRight: sidebarOnRight, in: layoutDirection)
    }

    /// The window's customized layout, or nil for today's chrome.
    /// The window's customized layout, its bars wrapped where the window
    /// is too narrow for them.
    /// The layout's plan as the window shows it now: its bars wrapped as
    /// the window's width asks, and what hides with the sidebar, or for the
    /// page only, hidden.
    private var plan: BrowserLayoutPlan? {
        model.layoutPlan?.wrapping(model.chrome.wrappedBars)
            .concealing(
                sidebarHidden: model.chrome.columnVisibility == .detailOnly, pageOnly: model.chrome.showsPageOnly)
    }

    /// Where the sidebar shows: nowhere in a customized layout without a
    /// side.
    private var sidebarPresentation: BrowserSidebarPresentation {
        guard let plan, plan.primary == nil else { return model.sidebarPresentation }
        return .collapsed
    }

    // MARK: - Actions - Presentation

    var body: some View {
        ZStack(alignment: .leading) {
            BrowserRootFullscreenContent(
                pages: model.pages,
                revealsSidebar: revealsSidebarInFullscreen,
                sidebarEdge: sidebarEdge
            ) {
                standardContent
            } sidebar: {
                sidebarSurface
                    .modifier(BrowserCommandPaletteBackgroundGuard(chrome: model.chrome))
            } controls: {
                shellControls
                    .modifier(BrowserCommandPaletteBackgroundGuard(chrome: model.chrome))
            }
            .animation(chromeAnimation(CrestMotion.collection), value: sidebarOnRight)
            .animation(
                model.sidebarAnimation(
                    model.isSidebarApproachingDock
                        ? CrestMotion.sidebarDockAttachment
                        : CrestMotion.sidebarMorph,
                    reduceMotion: reduceMotion
                ),
                value: model.chrome.columnVisibility
            )
            .animation(
                model.sidebarAnimation(
                    model.isSidebarApproachingDock
                        ? CrestMotion.sidebarDockAttachment
                        : model.isSidebarMorphing
                            ? CrestMotion.sidebarMorph
                            : CrestMotion.floatingPane,
                    reduceMotion: reduceMotion
                ),
                value: model.isFloatingSidebarPresented
            )
            .animation(
                model.sidebarAnimation(CrestMotion.sidebarDockApproach, reduceMotion: reduceMotion),
                value: model.isSidebarApproachingDock
            )
            // A sidebar side the layout hides until the pointer reaches it
            // keeps out of the way as a hidden sidebar does, and docks again
            // once the layout keeps it shown.
            .onChange(of: plan?.primary?.region.autoHides ?? false, initial: true) { wasHiding, hides in
                if hides {
                    model.chrome.hideSidebar()
                } else if wasHiding {
                    model.chrome.showSidebar()
                }
            }

            // Window focus gates the edge reveal in the shell and over a page
            // in full screen alike, so it is followed whichever shows.
            BrowserWindowFocusBridge(isWindowFocused: model.isWindowFocusedBinding)
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            // The window's chrome belongs to the window, not to the chrome a
            // fullscreen page hides: taking it down would restore the window's
            // style while AppKit is carrying it into fullscreen.
            // With the address bar on top the buttons stay at the window's top
            // left in every sidebar state, over the window's address bar or the
            // leading card's when the sidebar does not hold them. Otherwise
            // the sidebar's card carries them wherever it goes, across the
            // window too when it changes sides.
            if stylesWindow {
                BrowserNativeWindowControlsHost(model: model, anchor: windowControlsAnchor)
            }

            // A held Most Recent Tab shortcut shows the recent tabs over the
            // window, fullscreen page or not.
            BrowserRecentTabsLayer(chrome: model.chrome)

            // The card of the tab the sidebar is rested on shows beside the
            // sidebar and over the page, a floating sidebar's too.
            BrowserMacTabPreviewLayer(model: model)
        }
        // Notices stand in the top trailing corner of the page, below the
        // bars along its top, and over a fullscreen page too, so one posted
        // there is never lost.
        .overlayPreferenceValue(BrowserRootPageBoundsKey.self) { anchor in
            BrowserRootNoticeOverlayHost(model: model, anchor: anchor)
        }
        .overlayPreferenceValue(BrowserRootPageBoundsKey.self) { anchor in
            GeometryReader { proxy in
                let rect = anchor.map { proxy[$0] } ?? CGRect(origin: .zero, size: proxy.size)
                BrowserRootCommandPaletteLayer(
                    model: model,
                    shortcuts: shortcuts,
                    spaceSettingsPresentation: spaceSettingsPresentation,
                    commandSurfaceNamespace: commandSurfaceNamespace,
                    contentInsets: BrowserChromeAppearance.contentInsets(
                        for: rect, in: proxy.size, direction: layoutDirection
                    ),
                    fieldOrigin: proxy.frame(in: .global).origin
                )
            }
        }
        // One per-window host answers for every row and tile in this shell,
        // so the sidebar reads it from here rather than being handed a value
        // per tab through the tree between them.
        .environment(downloadFeedback)
        .environment(model.extensionTileLift)
        .environment(\.spacePagerPresentation, model.chrome.spacePagerPresentation)
        .onChange(
            of: model.chrome.utilityPresentation.isSidebarInteractionActive
        ) { _, isActive in
            model.sidebarInteractionChanged(
                isActive,
                reduceMotion: reduceMotion
            )
        }
        .modifier(BrowserRootPermissionObserver(model: model, reduceMotion: reduceMotion))
        .transaction { transaction in
            if reduceMotion {
                transaction.disablesAnimations = true
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .modifier(BrowserRootFullscreenSidebarObserver(model: model, revealsInFullscreen: revealsSidebarInFullscreen))
        .onChange(of: model.chrome.spaceShortcutSidebarRequest) {
            model.revealSidebarForSpaceShortcut(reduceMotion: reduceMotion)
        }
        .onChange(of: transientBrowsing.orphanedPeeks(in: model.browser), initial: true) {
            transientBrowsing.reconcilePeeks(in: model.browser)
        }
        .onChange(of: transientBrowsing.peekRequests, initial: true) {
            model.pages.retainPeekPages(for: transientBrowsing.peekRequests)
        }
    }

    private var standardContent: some View {
        ZStack(alignment: .leading) {
            BrowserSpaceManagerBackdrop(state: model.spaceManager)

            BrowserRootBackdrop(
                space: model.browser.shownSpace,
                spaces: model.browser.availableSpaces
            )
            .modifier(BrowserSpaceManagerRecede(state: model.spaceManager))
            .allowsHitTesting(model.chrome.layoutEditor == nil)

            pageAndSidebar
                // The stage keeps the page and the sidebar out of the way
                // under the Space manager itself.
                .modifier(BrowserSpaceManagerRecede(state: model.spaceManager, guardsContent: false))
                // The layout editor draws the chrome for itself over them.
                .allowsHitTesting(model.chrome.layoutEditor == nil)
                .accessibilityHidden(model.chrome.layoutEditor != nil)

            // Over the whole window, the sidebar and the page with its bars.
            // Its stage keeps out of the way under the command palette
            // itself.
            BrowserSpaceManager(model: model)

            // Over the whole window, the layout editor, which draws the
            // window's chrome for itself while it edits it.
            if let layoutEditor = model.chrome.layoutEditor {
                BrowserLayoutEditorView(
                    model: model, session: layoutEditor, commandSurfaceNamespace: commandSurfaceNamespace
                )
                .transition(.opacity)
                .zIndex(BrowserRootMetrics.utilityFanZIndex + 2)
            }

            BrowserMacDownloadFeedbackLayer(model: model, feedback: downloadFeedback)
                .zIndex(BrowserRootMetrics.utilityFanZIndex + 1)

            BrowserRootDragPreviewLayer(
                model: model,
                reduceMotion: reduceMotion
            )
        }
        .animation(chromeAnimation(CrestMotion.chrome), value: model.chrome.layoutEditor != nil)
        // A site's request that arrives while the layout editor covers the
        // window ends editing, so the request shows where it asks from.
        .onChange(of: model.pages.pendingPermissionRequestID) { _, requestID in
            if requestID != nil, model.chrome.layoutEditor != nil { model.chrome.closeLayoutEditor() }
        }
        // A split card carried when the editor opens goes back to its place,
        // as the editor covers what it would drop onto.
        .onChange(of: model.chrome.layoutEditor != nil) { _, isEditing in
            // What the person had begun on the browsing the editor covers
            // ends, and the sidebar's selection gives up the keyboard.
            guard isEditing else { return }
            model.splitCardLift.cancel()
            model.sidebarInteraction.cancel()
            model.browser.tabMultiSelection.ownsKeyboardFocus = false
        }
    }

    /// The page and the sidebar on the window's stage, which moves them
    /// between places frame by frame outside SwiftUI, and the controls along
    /// the sidebar's edge.
    private var pageAndSidebar: some View {
        let plan = plan
        let placement = BrowserShellStagePlacement(
            presentation: sidebarPresentation,
            width: plan?.primaryWidth(keeping: model.sidebarWidth) ?? model.sidebarWidth,
            edge: sidebarEdge, isApproachingDock: model.isSidebarApproachingDock)
        let insets =
            plan?.stageInsets(
                revealingTop: model.chrome.revealsTopBar, revealingBottom: model.chrome.revealsBottomBar,
                revealingSecondary: model.chrome.revealsSecondarySide) ?? .none
        return ZStack(alignment: .leading) {
            BrowserShellStagePageBounds(placement: placement, insets: insets)
            BrowserShellStage(
                placement: placement,
                motion: BrowserShellStageMotion(
                    slide: .chosen, reduceMotion: reduceMotion,
                    approachingDock: model.isSidebarApproachingDock, morphing: model.isSidebarMorphing),
                windowControls: windowControlsAnchor,
                isInert: { [model] in
                    model.chrome.isCommandPalettePresented || model.spaceManager.isPresented
                        || model.chrome.layoutEditor != nil
                },
                barsTakePage: { [chrome = model.chrome] in chrome.isBarFlyoutShown },
                sideFlyouts: model.chrome.sideFlyouts,
                pageBarHeight: model.showsWindowTopBar ? BrowserPageBarMetrics.topSectionHeight : 0,
                insets: insets,
                carriesWindowControls: plan?.sidebarCarriesWindowControls ?? true
            ) {
                BrowserSpacePageSurface(
                    model: model, transientBrowsing: transientBrowsing,
                    tabPromotionNamespace: tabPromotionNamespace, shortcuts: shortcuts
                )
                .clipped()
            } sidebar: {
                // A bar or a corner of its own that takes the sidebar's
                // corner stands where the sidebar would reach.
                sidebarSurface
                    .padding(plan.flatMap { plan in plan.primary.map(plan.insets(of:)) } ?? EdgeInsets())
            } pageBar: { page in
                Group {
                    if let plan {
                        layoutRegion(plan, flyoutChanged: { model.chrome.isBarFlyoutShown = $0 }) { pieces in
                            BrowserLayoutBarsLayer(
                                plan: plan, context: pieces, ends: barEnds(plan, placement: placement, insets: insets),
                                grid: plan.barGrid(sidebarWidth: model.sidebarWidth))
                        }
                    } else {
                        // Over the page and the sidebar alike, so the field it
                        // shares with the sidebar is never hidden under either
                        // while it moves between them.
                        BrowserWindowAddressBarLayer(
                            model: model, transientBrowsing: transientBrowsing, page: page,
                            commandSurfaceNamespace: commandSurfaceNamespace)
                    }
                }
            } secondary: {
                if let plan, let side = plan.secondary {
                    // A side that goes with the sidebar, or for the page
                    // only, slides off its edge as the page takes its room.
                    ZStack {
                        if side.hides {
                            BrowserLayoutHidingSide(edge: side.edge, width: plan.secondaryWidth, model: model) {
                                secondarySide(side, in: plan)
                            }
                        } else {
                            secondarySide(side, in: plan)
                                .transition(.move(edge: side.edge == .leading ? .leading : .trailing))
                        }
                    }
                    .padding(plan.insets(of: side))
                    .animation(chromeAnimation(CrestMotion.chrome), value: side.hides)
                }
            }
            // Where no wide side holds the Space's pieces, the Library opens
            // as a sidebar of its own over the page, between the bars.
            if let plan, plan.libraryStandsAlone {
                BrowserLayoutLibraryPanel(
                    model: model, edge: plan.libraryEdge, commandSurfaceNamespace: commandSurfaceNamespace
                )
                .padding(.top, insets.top)
                .padding(.bottom, insets.bottom)
            }
            // A customized layout without a side has no sidebar to resize or
            // reveal, and a rail keeps the width its layout gives it.
            if plan == nil || (plan?.primary != nil && plan?.primaryRailWidth == nil) {
                shellControls
                    // Clear of a bar or a corner of its own that takes the
                    // sidebar's corner.
                    .padding(plan.flatMap { plan in plan.primary.map(plan.insets(of:)) } ?? EdgeInsets())
                    .frame(maxWidth: .infinity, alignment: sidebarEdge == .leading ? .leading : .trailing)
                    .transaction { $0.animation = nil }
                    .modifier(BrowserCommandPaletteBackgroundGuard(chrome: model.chrome))
                    .modifier(BrowserSpaceManagerRecede(state: model.spaceManager))
            }
        }
    }

    /// How wide the sides stand at the bars' ends: the room the page leaves
    /// each, and a corner of its own's width, the side's whether it shows.
    private func barEnds(
        _ plan: BrowserLayoutPlan, placement: BrowserShellStagePlacement, insets: BrowserShellStageInsets
    ) -> BrowserLayoutBarsLayer.Ends {
        let primaryWidth = plan.primaryWidth(keeping: model.sidebarWidth)
        func room(_ edge: HorizontalEdge) -> CGFloat {
            plan.primary?.edge == edge ? placement.reserve : plan.secondary?.edge == edge ? insets.secondaryRoom : 0
        }
        func corner(_ edge: HorizontalEdge) -> CGFloat {
            plan.primary?.edge == edge ? primaryWidth : plan.secondary?.edge == edge ? insets.secondaryWidth : 0
        }
        return BrowserLayoutBarsLayer.Ends(
            leadingSide: room(.leading), trailingSide: room(.trailing), leadingCorner: corner(.leading),
            trailingCorner: corner(.trailing))
    }

    /// A region of a customized layout, with the window's sidebar context.
    private func layoutRegion<Content: View>(
        _ plan: BrowserLayoutPlan, flyoutChanged: ((Bool) -> Void)? = nil,
        @ViewBuilder content: @escaping (BrowserLayoutPieceContext) -> Content
    ) -> some View {
        BrowserRootSidebarContextReader(model: model) { context in
            BrowserLayoutRegionContent(
                model: model, context: context, plan: plan, windowControls: windowControlsAnchor,
                commandSurfaceNamespace: commandSurfaceNamespace, flyoutChanged: flyoutChanged, content: content)
        }
    }

    /// The side across the window from the sidebar, on the sidebar's
    /// surface, docked, as wide as the stage lets it be.
    private func secondarySide(_ side: BrowserLayoutPlan.Side, in plan: BrowserLayoutPlan) -> some View {
        GeometryReader { proxy in
            // The region stands around the card, which clips what it holds
            // to its shape, so a list that grows out of the side, as the
            // Space Selector's does beside a rail, stands over the page.
            layoutRegion(plan, flyoutChanged: { model.chrome.sideFlyouts.showsSecondary = $0 }) { pieces in
                BrowserRootSidebarSurfaceLayer(
                    presentation: .docked,
                    width: min(plan.secondaryWidth, proxy.size.width),
                    edge: side.edge,
                    space: model.browser.shownSpace,
                    reduceTransparency: reduceTransparency,
                    spaces: model.browser.availableSpaces,
                    isRevealedByPointer: false,
                    isResizing: false,
                    isMorphing: false,
                    hoverChanged: { _ in },
                    content: {
                        BrowserLayoutSideContent(
                            side: side, context: pieces, holdsPager: false,
                            tabPromotionNamespace: tabPromotionNamespace)
                    })
            }
        }
    }

    private var sidebarSurface: some View {
        Group {
            if let plan, let side = plan.primary {
                // The region stands around the card, which clips what it
                // holds to its shape, so a list that grows out of the side,
                // as the Space Selector's does beside a rail, stands over the
                // page.
                layoutRegion(plan, flyoutChanged: { model.chrome.sideFlyouts.showsSidebar = $0 }) { pieces in
                    sidebarCard {
                        BrowserLayoutSideContent(
                            side: side, context: pieces, holdsPager: true, tabPromotionNamespace: tabPromotionNamespace)
                    }
                }
            } else {
                sidebarCard {
                    BrowserRootSidebarContent(
                        model: model,
                        commandSurfaceNamespace: commandSurfaceNamespace,
                        tabPromotionNamespace: tabPromotionNamespace
                    )
                }
            }
        }
        .background {
            BrowserSidebarPointerNavigationHost(model: model)
        }
        // A floating sidebar keeps Split View from handing the pointer to
        // the card beneath it.
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            model.splitCoveringChrome.sidebarFrame = $0
        }
    }

    /// The sidebar's card around `content`.
    private func sidebarCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        BrowserRootSidebarSurfaceLayer(
            presentation: sidebarPresentation,
            width: plan?.primaryWidth(keeping: model.sidebarWidth) ?? model.sidebarWidth,
            edge: sidebarEdge,
            space: model.browser.shownSpace,
            reduceTransparency: reduceTransparency,
            spaces: model.browser.availableSpaces,
            isRevealedByPointer: model.isFloatingSidebarRevealedByPointer,
            isResizing: model.sidebarWidthTransaction.isResizing,
            isMorphing: model.isSidebarMorphing,
            hoverChanged: { model.sidebarSurfaceHoverChanged($0, reduceMotion: reduceMotion) },
            content: {
                content()
                    // A drag against its floor shakes what the sidebar holds,
                    // as a field refuses what it can't take; the window's
                    // buttons stay.
                    .modifier(CrestBoundaryShake(hits: model.sidebarFloorHits))
                    // The window's buttons ride on the card along its top
                    // edge, or in a customized layout wherever their piece
                    // stands.
                    .overlay(alignment: .top) {
                        if plan == nil {
                            BrowserWindowControlsAnchorMarker(anchor: windowControlsAnchor)
                                .frame(maxWidth: .infinity)
                                .frame(height: 1)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
            })
    }

    private var shellControls: some View {
        BrowserRootShellControls(
            model: model, storedSidebarWidth: $storedSidebarWidth, sidebarEdge: sidebarEdge)
    }
}

/// Tab selection is observed here so the ordinary shell's inputs stay stable
/// when only the page occupying it changes.
///
/// A page alone in full screen keeps the sidebar's hover area when the person
/// asked for it, and the sidebar floats over the page without moving it.
private struct BrowserRootFullscreenContent<Content: View, Sidebar: View, Controls: View>: View {
    let pages: BrowserPagePool
    let revealsSidebar: Bool
    let sidebarEdge: HorizontalEdge
    @ViewBuilder let content: Content
    @ViewBuilder let sidebar: Sidebar
    @ViewBuilder let controls: Controls

    var body: some View {
        if let page = pages.activePage, page.isContentFullscreen {
            ZStack(alignment: .leading) {
                BrowserPlatformWebView(
                    page: page,
                    isPageActive: true,
                    focusRestorationGate: .suppressed
                )
                .environment(\.browserPagePresentationWindowID, pages.windowID)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.black)

                if revealsSidebar {
                    sidebar.frame(maxWidth: .infinity, alignment: edgeAlignment)
                    controls.frame(maxWidth: .infinity, alignment: edgeAlignment)
                }
            }
            .ignoresSafeArea()
        } else {
            content
        }
    }

    private var edgeAlignment: Alignment {
        sidebarEdge == .leading ? .leading : .trailing
    }
}

private struct BrowserRootPermissionObserver: ViewModifier {
    // MARK: - Types

    /// The active page's waiting request, and whether the sidebar's field is
    /// where it asks.
    private struct Prompt: Equatable {
        let requestID: UUID?
        let asksInSidebar: Bool
    }

    // MARK: - Variables

    let model: BrowserRootModel
    let reduceMotion: Bool

    /// A page card's bar asks on its own card, as a split's cards always do,
    /// so the sidebar comes out only while its field is where the request
    /// asks: when a request arrives there, or when a request still waiting
    /// moves there, as the address bar returns to the sidebar or a split ends.
    func body(content: Content) -> some View {
        content.onChange(of: prompt) { _, prompt in
            if prompt.requestID != nil, prompt.asksInSidebar {
                model.presentFloatingSidebar(reduceMotion: reduceMotion)
            }
        }
    }

    private var prompt: Prompt {
        Prompt(
            requestID: model.pages.pendingPermissionRequestID,
            asksInSidebar: model.layoutPlan.map { $0.sidebarHoldsSiteRoute }
                ?? (!model.showsPageCardBars && !model.presentsSplitBars))
    }
}

/// Reads `isCommandPalettePresented` in a leaf view so toggling the command
/// palette never invalidates `BrowserRootShell.body`.
private struct BrowserSidebarPointerNavigationHost: View {
    let model: BrowserRootModel

    var body: some View {
        BrowserSidebarPointerNavigation(
            isSidebarVisible:
                model.sidebarPresentation.showsSidebar
                && !model.chrome.isCommandPalettePresented,
            perform: model.handleAuxiliaryMouseAction,
            navigationTargets: { [pages = model.pages] in pages.livePages },
            activeTarget: { [pages = model.pages] in pages.activePage }
        )
    }
}

/// Reads `showsPageCardBars` in a leaf view so swapping address bar placement
/// never invalidates `BrowserRootShell.body`. The Space manager's bar holds
/// the window's buttons at its leading end while it stands over the window.
/// Over a split they share the line of its cards' bars.
private struct BrowserNativeWindowControlsHost: View {
    let model: BrowserRootModel
    let anchor: BrowserWindowControlsAnchor

    var body: some View {
        let managesSpaces = model.spaceManager.isPresented
        let presentation = model.sidebarPresentation
        // The sidebar carries the buttons while it holds the window's strip.
        // With the address bar on top they keep AppKit's place, or a split's
        // bars' line, which a sidebar beside them lifts them off as it docks.
        // Over the Space manager they keep AppKit's place.
        let isCarried = !model.showsPageCardBars && !managesSpaces
        BrowserNativeWindowControlsBridge(
            // The layout editor draws the buttons for itself.
            isVisible: (presentation.showsWindowControls || !isCarried) && model.chrome.layoutEditor == nil,
            anchor: anchor,
            carriesControls: isCarried,
            centerY: managesSpaces ? nil : model.windowControlsCenterOverCards
        )
        .frame(maxWidth: .infinity)
        .frame(height: 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Computes notice padding in a leaf view so address-bar placement changes do
/// not rebuild `BrowserRootShell.body`.
private struct BrowserRootNoticeOverlayHost: View {
    let model: BrowserRootModel
    let anchor: Anchor<CGRect>?
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        GeometryReader { proxy in
            BrowserNoticeLayer(notices: model.chrome.notices)
                .padding(noticeArea(page: anchor.map { proxy[$0] }, in: proxy.size))
        }
    }

    private func noticeArea(page: CGRect?, in size: CGSize) -> EdgeInsets {
        guard let page, model.pages.activePage?.isContentFullscreen != true else { return EdgeInsets() }
        var insets = BrowserChromeAppearance.contentInsets(for: page, in: size, direction: layoutDirection)
        if model.showsPageCardBars || model.presentsSplitBars {
            insets.top += BrowserPageBarMetrics.topSectionHeight
        }
        return insets
    }
}

/// Observes `activePage?.isContentFullscreen` in a leaf modifier so switching
/// pages or toggling fullscreen never invalidates `BrowserRootShell.body`.
private struct BrowserRootFullscreenSidebarObserver: ViewModifier {
    let model: BrowserRootModel
    let revealsInFullscreen: Bool

    private var revealsOverFullscreenPage: Bool {
        revealsInFullscreen && model.pages.activePage?.isContentFullscreen == true
    }

    func body(content: Content) -> some View {
        content.onChange(of: revealsOverFullscreenPage, initial: true) { _, reveals in
            model.fullscreenSidebarRevealChanged(reveals)
        }
    }
}

/// Observes `isCommandPalettePresented` in a leaf modifier so toggling the
/// command palette never invalidates `BrowserRootShell.body`.
private struct BrowserCommandPaletteBackgroundGuard: ViewModifier {
    let chrome: BrowserChromeState

    func body(content: Content) -> some View {
        let isPresented = chrome.isCommandPalettePresented
        content
            .allowsHitTesting(!isPresented)
            .accessibilityHidden(isPresented)
    }
}
