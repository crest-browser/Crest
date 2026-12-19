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

    /// The context for a piece lifted off the layout, which draws as it
    /// stands in the editor but is not itself editable.
    var lifted: Self {
        var context = self
        context.editor = nil
        context.isInEditor = true
        return context
    }
}

/// How a piece stands where it is placed: across a bar or a side's button
/// row, down a side's column, or in a rail.
struct BrowserLayoutPieceForm: Equatable {
    // MARK: - Static Variables

    /// In a bar along the page's top or bottom.
    static let bar = BrowserLayoutPieceForm(isAcross: true, isRail: false, isInSide: false)
    /// In a button row across a side.
    static let row = BrowserLayoutPieceForm(isAcross: true, isRail: false, isInSide: true)
    /// Down a side's column, as wide as the side.
    static let column = BrowserLayoutPieceForm(isAcross: false, isRail: false, isInSide: true)
    /// In a narrow rail of icons.
    static let rail = BrowserLayoutPieceForm(isAcross: false, isRail: true, isInSide: true)
    /// Held at an end of the address field, as small as the field's own
    /// buttons.
    static let held = BrowserLayoutPieceForm(isAcross: true, isRail: false, isInSide: false, isHeld: true)

    // MARK: - Variables

    /// Whether the piece lies along a row rather than down a column.
    let isAcross: Bool
    /// Whether the piece draws as an icon in a rail.
    let isRail: Bool
    /// Whether the piece stands in a side.
    let isInSide: Bool
    /// Whether the piece is a button the address field holds.
    var isHeld = false
}

/// One piece of a customized layout, drawn by the controls today's chrome
/// already uses: the window's buttons, navigation, the address field and the
/// Space's own pieces.
///
/// This is where the core's kinds of piece become the Mac's views, so it is
/// the one place that tells them apart.
struct BrowserLayoutPieceView: View {
    // MARK: - Static Variables

    /// The most Spaces a rail's Space switcher shows before it scrolls.
    static let railSpacesShown = 6

    // MARK: - Variables

    let piece: LayoutPiece
    let form: BrowserLayoutPieceForm
    let context: BrowserLayoutPieceContext

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.browserSidebarWidgetRuntime) private var widgetRuntime
    @Environment(\.browserLayoutGrid) private var grid
    @Environment(\.browserLayoutSpansRows) private var spansRows
    /// The Space whose sidebar page the piece stands on, where it does.
    @Environment(\.sidebarSpacePresentation) private var sidebarPage

    private var model: BrowserRootModel { context.model }
    private var kind: LayoutPieceKind { piece.kind }

    // MARK: - Actions - Presentation

    var body: some View {
        // A widget across a bar or down a rail shows only while it has
        // something to show, and keeps no room while it hasn't.
        if !isAbsentWidget, pinReach != 0 {
            sized
        }
    }

    /// The piece on the grid: a control in its cells, a piece sized in
    /// units across its row as wide as they reach, and down a rail, or a
    /// side in the editor, as tall as they reach, or shorter where its side
    /// runs short.
    private var sized: some View {
        content
            .frame(width: unitsWidth == nil ? fixedWidth : nil, height: fixedHeight)
            .frame(
                minWidth: leastWidth, maxWidth: growsAcross ? .infinity : unitsWidth, minHeight: leastHeight,
                idealHeight: unitsHeight, maxHeight: growsDown ? .infinity : unitsHeight)
    }

    /// The width a piece sized in grid units draws at while its row has room;
    /// a narrow row may draw it as narrow as the piece's least width.
    private var unitsWidth: CGFloat? {
        // Pins across stand as long as their cells, whatever their least.
        if pinReach != nil, form.isAcross { return fixedWidth }
        if sizesToExtensions { return nil }
        guard kind.controlUnits == nil, kind.minimumWidth > 0, let fixedWidth,
            BrowserLayoutPlan.leastWidth(of: piece) < fixedWidth
        else { return nil }
        return fixedWidth
    }

    private var leastWidth: CGFloat? {
        if sizesToExtensions { return nil }
        // Pins across squeeze as far as their least, and scroll, where their
        // row runs short.
        if pinReach != nil, form.isAcross, let fixedWidth { return min(CGFloat(kind.minimumWidth), fixedWidth) }
        return growsAcross || unitsWidth != nil ? BrowserLayoutPlan.leastWidth(of: piece) : nil
    }

    @ViewBuilder private var content: some View {
        if context.isInEditor, kind == .pinnedExtensions {
            extensionPlaces
        } else if context.isInEditor, standsInForContent {
            BrowserLayoutPiecePlaceholder(kind: kind, form: form)
        } else if context.isInEditor, kind == .addressField, !form.isRail {
            BrowserLayoutAddressPicture(context: context, piece: piece)
        } else if context.isInEditor, kind == .addressField || kind == .siteControls {
            BrowserLayoutFieldStandIn(kind: kind, form: form)
        } else if context.isInEditor, kind == .library {
            BrowserLayoutLibraryPicture(context: context, controlSize: plate)
        } else if context.isInEditor, kind.controlUnits != nil, kind != .windowButtons {
            controlPicture
        } else if kind == .windowButtons {
            windowButtons
        } else if kind == .back || kind == .forward {
            historyControl(kind == .back ? .back : .forward)
        } else if kind == .reload {
            reloadControl
        } else if kind == .sidebarButton {
            sidebarButton
        } else if kind == .siteControls {
            siteControls
        } else if kind == .addressField {
            addressField
        } else if kind == .pinnedTabs, form != .column {
            // In a line, each Space in a swipe's view shows its own, and a
            // locked one the room they keep.
            BrowserLayoutPinStrip(
                model: model, form: form, holds: Int(piece.units) * lines, showsPlaces: context.isInEditor,
                lines: lines)
        } else if kind == .pinnedExtensions {
            pinnedExtensions
        } else if kind == .pinnedTabs || kind == .openTabs, context.isShownSpaceLocked {
            BrowserLayoutBrowsingStandIn(kind: kind, form: form, isLocked: true)
        } else if form == .column, kind.isPerSpace {
            // Down a wide side, as the sidebar draws them.
            BrowserLayoutSpacePiece(piece: piece, context: context, takesInput: !context.isInEditor)
        } else if kind == .openTabs {
            BrowserLayoutTabStrip(model: model, form: form, pages: !context.isInEditor)
        } else if kind == .spaceSwitcher {
            spaceSwitcher
        } else if kind == .spaceSelector {
            BrowserLayoutSpaceSelector(
                browser: model.browser, form: form, presentation: context.spaceSelector,
                isInEditor: context.isInEditor)
        } else if kind == .extensions {
            BrowserLayoutExtensionsButton(context: context, form: form, plate: plate)
        } else if kind == .newTab {
            glyphButton(kind, action: model.openNewTab)
        } else if kind == .library {
            library
        } else if kind == .spaceManager {
            spaceManager
        } else if kind == .downloads {
            // As the Library's button: new files pile on it, and its pointer
            // lists them.
            BrowserSidebarLibraryButton(
                context: context.sidebar, flyout: context.libraryFlyout, surface: .downloads, carriesDownloads: true
            )
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
            .disabled(!model.showsUtilityPane)
        } else if kind == .archive || kind == .history {
            libraryView(kind == .archive ? .archive : .history)
        } else if kind == .share {
            glyphButton(kind) { model.pages.activePage?.sharePage() }
                .disabled(model.pages.activePage == nil)
        } else if kind == .copyLink {
            glyphButton(kind) {
                guard model.pages.activePage?.copyPageLink() == true else { return }
                BrowserNoticeCenter.shared.post(.urlCopied)
            }
            .disabled(model.pages.activePage?.live.documentURL == nil)
        } else if kind == .widgets {
            widgets
        } else {
            flexibleSpace
        }
    }

    /// Whether the piece takes the room its pinned extensions take, which
    /// they measure themselves: the room its size keeps while the Space has
    /// any, more for more, and none while it has none. The editor keeps the
    /// room its size holds while there are none, to show where they go.
    private var sizesToExtensions: Bool {
        kind == .pinnedExtensions
    }

    /// Whether the editor draws the piece as a placeholder: one that shows
    /// only while it has something to show, or room that holds nothing.
    private var standsInForContent: Bool {
        kind == .pinnedExtensions || kind == .flexibleSpace
    }

    // MARK: - Actions - Size

    /// Whether the piece takes the room its row has left.
    private var growsAcross: Bool {
        form.isAcross && (piece.grows || kind == .flexibleSpace) && kind.controlUnits == nil
    }

    /// Whether the piece takes the room its side's column or rail has left:
    /// down a wide side, as it is set to, and down a rail, as a flexible
    /// space always does.
    private var growsDown: Bool {
        guard !form.isAcross else { return false }
        return form == .column ? BrowserLayoutPlan.growsDownSide(piece) : piece.grows || kind == .flexibleSpace
    }

    /// Whether the piece stands as tall as its units reach down its side:
    /// always in a rail, and in the editor's picture of a side's column.
    private var standsInUnitsDown: Bool {
        form.isRail || (context.isInEditor && form == .column)
    }

    /// The plate a control's button fills: its columns across a row or a
    /// bar, a cell tall, and a cell down a rail.
    private var plate: CGSize {
        if form.isHeld { return BrowserSiteControlMetrics.triggerSize }
        return CGSize(width: fixedWidth ?? BrowserLayoutPlan.unit, height: BrowserLayoutPlan.unit)
    }

    private var fixedWidth: CGFloat? {
        // A button the field holds is as wide as the field's own.
        if form.isHeld { return BrowserSiteControlMetrics.triggerSize.width }
        // A rail is one cell wide.
        if form.isRail { return BrowserLayoutPlan.unit }
        // A control stands in its columns, the window's buttons in two.
        if let units = kind.controlUnits { return grid.span(Int(units)) }
        guard form.isAcross, !growsAcross, !sizesToExtensions else { return nil }
        // Pins take a cell each, and none while there are none.
        if let pinReach { return pinReach }
        return grid.span(max(1, Int(piece.units)))
    }

    /// How far the pinned tabs reach across a bar or a row, or down a rail:
    /// the shown Space's cells, and while a Space swipe moves, from the
    /// Space it leaves to the one it heads for along the swipe, so the room
    /// beside them gives and takes as it goes. None while there are none;
    /// nil for any other piece, or pins down a wide side.
    private var pinReach: CGFloat? {
        guard kind == .pinnedTabs, form != .column else { return nil }
        guard !context.isInEditor, let sample = model.layoutSwipe.sample,
            let leading = model.browser.spaceModel(sample.leadingID),
            let trailing = model.browser.spaceModel(sample.trailingID)
        else { return reach(ofPins: pinCells(in: model.browser.shownSpace)) }
        let start = reach(ofPins: pinCells(in: leading))
        let end = reach(ofPins: pinCells(in: trailing))
        return start == end ? start : sample.ease(start, end)
    }

    /// How far `cells` pins reach along their line.
    private func reach(ofPins cells: Int) -> CGFloat {
        BrowserLayoutPinStrip.reach(
            ofCells: cells, form: form, grid: grid, lines: lines, holds: Int(piece.units) * lines)
    }

    /// How many cells the pinned tabs of `space` take across a bar or a
    /// row, or down a rail.
    private func pinCells(in space: SpaceModel?) -> Int {
        BrowserLayoutPinStrip.cells(
            pins: space?.shownPins.count ?? 0, form: form, grid: grid, holds: Int(piece.units) * lines,
            showsPlaces: context.isInEditor,
            isLocked: space.map { context.sidebar.spaceAccess.isLocked($0) } ?? false,
            carryingTab: space.map(model.sidebarInteraction.carriesTab(into:)) ?? false, lines: lines)
    }

    /// How many rows of cells the piece's pins stand in across a bar: both
    /// of a two-row bar's where it takes them, and one anywhere else.
    private var lines: Int {
        spansRows && form.isAcross ? LayoutEdge.maximumBarRows : 1
    }

    /// A control is one cell tall, as is everything across a row but a
    /// field, which is a field tall, as the address field is anywhere but a
    /// rail.
    private var fixedHeight: CGFloat? {
        if form.isHeld { return BrowserSiteControlMetrics.triggerSize.height }
        if spansRows { return BrowserLayoutPlan.spanningHeight }
        // The editor's widget deck down a side stands as tall as its card.
        if context.isInEditor, form == .column, kind == .widgets { return BrowserLayoutPlan.widgetsHeight }
        if !form.isRail, kind == .addressField || (form.isAcross && BrowserLayoutPlan.standsAsField(kind)) {
            return BrowserLayoutPlan.fieldHeight
        }
        if kind.controlUnits != nil || form.isAcross || kind == .addressField { return BrowserLayoutPlan.unit }
        return nil
    }

    /// How tall a piece down a rail, or a side in the editor, stands while
    /// its side has room: as tall as its units reach, or down a side as its
    /// rows, as the open tabs count theirs in tab rows.
    private var unitsHeight: CGFloat? {
        guard fixedHeight == nil, standsInUnitsDown, !sizesToExtensions else { return nil }
        if form.isRail, let pinReach { return max(BrowserLayoutPlan.unit, pinReach) }
        if form == .column, let rows = BrowserLayoutPlan.rowsHeight(of: piece) { return rows }
        return BrowserLayoutPlan.span(max(1, Int(piece.units)))
    }

    /// The least a piece down a rail, or a side in the editor, draws at
    /// where its side runs short, as the editor shares the side.
    private var leastHeight: CGFloat? {
        guard let unitsHeight else { return nil }
        return BrowserLayoutPlan.leastHeight(of: piece, standing: unitsHeight, inRail: form.isRail)
    }

    // MARK: - Actions - Pieces

    /// The window's buttons, which the editor draws for itself.
    @ViewBuilder private var windowButtons: some View {
        if context.isInEditor {
            BrowserLayoutWindowButtonsGlyph()
        } else {
            windowButtonsRoom
        }
    }

    /// The cells the window's own buttons stand in. They are AppKit's, so a
    /// marker tells the window where to put them: as far along and down from
    /// their own place as centres them in the cells.
    private var windowButtonsRoom: some View {
        Color.clear
            .overlay(alignment: .topLeading) {
                GeometryReader { proxy in
                    let reach = Self.windowButtonsReach(in: proxy.size)
                    BrowserWindowControlsAnchorMarker(anchor: context.windowControls)
                        .frame(width: reach.width, height: 1)
                        .padding(.leading, reach.minX)
                        .padding(.top, reach.minY)
                        .allowsHitTesting(false)
                }
            }
            .background { BrowserWindowTitleBarSurface() }
            .accessibilityHidden(true)
    }

    /// Where the window's own buttons stand in AppKit's title bar: their
    /// first one's distance from the window's edge, and their centre's
    /// height.
    private static let nativeWindowButtons = (inset: BrowserLayoutPlan.windowButtonsStart, centerY: CGFloat(26))

    /// The marker's span in the room of `size` the buttons take: AppKit's
    /// place for them, moved so they stand where the room puts its columns,
    /// as far in from its start as AppKit's are from the window's edge
    /// past a side's inset, centred down it. A marker at the room's start
    /// and the window's top leaves them where AppKit puts them.
    static func windowButtonsReach(in size: CGSize) -> CGRect {
        let native = nativeWindowButtons
        let along = -BrowserLayoutGrid.inset
        return CGRect(x: along, y: size.height / 2 - native.centerY, width: size.width - along, height: 1)
    }

    private var navigationPort: BrowserSidebarNavigationPort {
        BrowserSidebarNavigationPort(
            pages: model.pages, browser: model.browser, showHistory: { model.chrome.presentUtility(.history) })
    }

    private var metrics: BrowserSidebarNavigationControlMetrics {
        BrowserInteractionCapabilities().navigationControlMetrics
    }

    private func historyControl(_ direction: BrowserSidebarNavigationControl) -> some View {
        BrowserSidebarNavigationHistoryControl(direction: direction, port: navigationPort, metrics: metrics)
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
    }

    /// Whether the shown page is a local one, whose reload offers a menu.
    private var isDeveloperMode: Bool {
        navigationPort.activeURL()?.isLocalDevelopmentAddress == true
    }

    private var reloadControl: some View {
        let port = navigationPort
        return BrowserReloadControl(
            isLoading: port.isLoading(),
            isDeveloperMode: isDeveloperMode,
            reloadOrStop: port.reloadOrStop,
            reload: port.reload,
            reloadFromOrigin: port.reloadFromOrigin,
            clearCookiesAndReload: port.clearCookiesAndReload,
            isEnabled: port.hasActivePage(),
            // A local page's menu shares the column with the button.
            reloadControlSize: isDeveloperMode
                ? CGSize(width: max(0, plate.width - metrics.reloadMenuControlSize.width), height: plate.height)
                : plate,
            menuControlSize: metrics.reloadMenuControlSize,
            symbolPointSize: metrics.reloadSymbolPointSize
        )
        .labelStyle(.iconOnly)
        .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
    }

    private var sidebarButton: some View {
        let action = model.sidebarPresentation.sidebarToggleAction
        return Button(
            String(localized: action.title),
            systemImage: context.plan.primary?.edge == .trailing ? "sidebar.right" : "sidebar.left"
        ) {
            model.toggleSidebar(reduceMotion: reduceMotion)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
        .help(Text(action.title))
        .disabled(context.plan.primary == nil)
        .accessibilityIdentifier("browser-sidebar-toggle")
    }

    /// The Site Controls of the page a site's request waits on, or else of the
    /// page the page commands act on, standing on their own so its prompts
    /// have a place wherever the address field stands, or with none.
    @ViewBuilder private var siteControls: some View {
        if let space = model.browser.shownSpace, let page = model.pages.promptPage, page.live.displayURL != nil,
            !model.browser.isDeleting(space.id)
        {
            BrowserSiteControlButton(
                configuration: BrowserSiteControlConfiguration(
                    page: page, space: space, selectedTabID: model.browser.selectedTabID(in: space.id),
                    presentationChanged: { model.chrome.utilityPresentation.setSiteControlPresented($0) },
                    contextMenuPresentationChanged: {
                        model.chrome.utilityPresentation.setSiteControlContextMenuPresented($0)
                    },
                    // In a bar that hides, the field's own control asks
                    // instead, when a field carries one.
                    presentsRequests: context.plan.showsSiteControlsAlone
                        || !context.plan.placesFieldWithSiteControls)
            )
            // A new page to ask for makes a new control, so the popover open
            // for one page never shows another's.
            .id(ObjectIdentifier(page))
            .waitingPromptHosts(of: model.pages)
        } else {
            Image(systemName: kind.symbol)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var addressField: some View {
        if let space = model.browser.shownSpace {
            if form.isRail {
                glyphButton(kind) { model.chrome.openLocation(model.address) }
            } else if form.isInSide {
                // In the Library's side, the field turns into the Library's
                // search while it is open, as the sidebar's field does.
                ZStack {
                    if let surface = context.sidebar.utilityPresentation.surface, standsInPagerSide {
                        librarySearch(surface, in: space)
                            .transition(.opacity)
                    } else {
                        liveAddress(space)
                            .transition(.opacity)
                    }
                }
                .animation(
                    CrestMotion.spaceSwipe.unlessReducingMotion(reduceMotion),
                    value: context.sidebar.utilityPresentation.surface != nil)
            } else {
                liveAddress(space)
            }
        }
    }

    /// The field as it stands in the window, paging with a Space swipe, or
    /// at rest in the editor's picture.
    @ViewBuilder private func liveAddress(_ space: SpaceModel) -> some View {
        if context.isInEditor {
            addressBand(space)
        } else {
            pagedAddress(space)
        }
    }

    /// The field as a Space swipe pages it: the field stays, and each Space
    /// the swipe has in view draws its address and buttons in it, sliding
    /// through as the swipe goes, so the address the swipe leaves slides out
    /// and the arriving one slides in behind it.
    private func pagedAddress(_ space: SpaceModel) -> some View {
        let swipe = model.layoutSwipe
        let sample = swipe.sample
        let spaceIDs = swipe.spaceIDs(shownID: space.id)
        return GeometryReader { proxy in
            ZStack {
                ForEach(spaceIDs, id: \.self) { spaceID in
                    if let shown = model.browser.spaceModel(spaceID) {
                        addressBand(space, showing: shown)
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .modifier(BrowserLayoutSpacePage(sample: sample, spaceID: spaceID, step: proxy.size.width))
                            .allowsHitTesting(spaceID == space.id)
                            .accessibilityHidden(spaceID != space.id)
                    }
                }
            }
            // A settling slide moves the contents on its own curve, wherever
            // the field stands.
            .animation(swipe.settleAnimation, value: sample)
        }
        .environment(\.browserAddressFieldDrawsSurface, false)
        .modifier(BrowserLayoutSpacePageEnds(travel: swipe.travel, softens: sample != nil && !reduceMotion))
        .background { addressSurface(space) }
    }

    /// The field's surface under the contents a swipe pages, which stays as
    /// they slide: the shown page loading across it, its ring while the
    /// field is edited, and a click on it opening the field.
    private func addressSurface(_ space: SpaceModel) -> some View {
        let page = model.pages.activePage
        let handoff = model.commandPaletteHandoff(reduceMotion: reduceMotion)
        return Color.clear
            .browserAddressFieldSurface(
                metrics: BrowserInteractionCapabilities().addressFieldMetrics,
                progress: 0,
                progressProvider: { page?.estimatedProgress ?? 0 },
                isLoading: page?.live.isLoading == true,
                isEditing: model.isAddressEditingBinding.wrappedValue,
                branding: space.settings.look,
                activate: { model.chrome.openLocation(model.address) }
            )
            .modifier(SurfaceToneAppearance())
            // It goes as the field turns into the command palette, as the
            // field's own surface does.
            .animation(handoff.fieldAnimation.unlessReducingMotion(reduceMotion)) {
                $0.opacity(handoff.fieldOpacity)
            }
    }

    /// Whether the piece stands in the side that holds the Space pager,
    /// where the Library opens.
    private var standsInPagerSide: Bool {
        guard let primary = context.plan.primary, primary.mountsPager else { return false }
        return primary.region.items.contains { item in
            BrowserLayoutPlan.pieces(in: item).contains { $0.id == piece.id }
        }
    }

    /// The search of the Space's Library, led by the Space's crest and
    /// ending with the switch between rows and tiles.
    private func librarySearch(_ surface: BrowserUtilitySurface, in space: SpaceModel) -> some View {
        let sidebar = context.sidebar
        return BrowserUtilitySearchToolbar(
            surface: surface,
            searchText: sidebar.utilitySearchText,
            morphNamespace: context.commandSurfaceNamespace,
            morph: .utilitySearch(spaceID: space.id),
            space: space.identity,
            focusRequest: sidebar.utilityPresentation.searchFocusRequest,
            consumeFocusRequest: { request, surface in
                guard !sidebar.spaceAccess.isLocked(space) else { return false }
                return sidebar.utilityPresentation.consumeSearchFocusRequest(request, for: surface)
            }
        )
        // In the field's own ink, as the address field is.
        .modifier(SurfaceToneAppearance())
    }

    private func addressBand(_ space: SpaceModel, showing: SpaceModel? = nil) -> some View {
        SpaceSidebarAddressBand(
            space: space,
            offersSiteControls: !model.browser.isDeleting(space.id),
            selectedTabID: model.browser.selectedTabID(in: space.id),
            pages: model.pages,
            spaceAccess: model.spaceAccess,
            capabilities: BrowserInteractionCapabilities(),
            address: model.addressBinding,
            isAddressEditing: model.isAddressEditingBinding,
            addressSpaceID: { model.addressSpaceID },
            addressFocusRequest: model.chrome.addressFocusRequest,
            activateAddress: { model.chrome.openLocation(model.address) },
            submitAddress: model.submitAddress,
            commandSurfaceNamespace: context.commandSurfaceNamespace,
            commandPaletteHandoff: model.commandPaletteHandoff(reduceMotion: reduceMotion),
            siteControlPresentationChanged: {
                model.chrome.utilityPresentation.setSiteControlPresented($0)
            },
            siteControlContextMenuPresentationChanged: {
                model.chrome.utilityPresentation.setSiteControlContextMenuPresented($0)
            },
            // Down a side, its piece stands in line with the
            // Space's pages.
            horizontalInset: 0,
            // A Site Controls piece of its own takes the page's
            // prompts; the field keeps its other buttons.
            showsSiteControlButton: !context.plan.showsSiteControlsAlone,
            held: context.plan.heldButtons(of: piece),
            heldButton: { held in
                AnyView(
                    BrowserLayoutPieceView(
                        piece: LayoutPiece(
                            id: held.id, kind: held.kind, units: 1, grows: false, breadth: 0, weight: 1,
                            holds: nil),
                        form: .held, context: context))
            },
            showing: showing
        )
        .modifier(SurfaceToneAppearance())
        .environment(\.guardsTitleBarInput, false)
    }

    @ViewBuilder private var spaceSwitcher: some View {
        if form.isRail {
            spaceColumn
        } else {
            spaceStrip
        }
    }

    /// A rail's Space switcher: each Space's crest, one above the other, up
    /// to `railSpacesShown` of them, the rest a scroll away, with the shown
    /// Space kept in view.
    private var spaceColumn: some View {
        let spaces = context.sidebar.availableSpaces
        let spacing: CGFloat = 4
        let shown = CGFloat(min(spaces.count, Self.railSpacesShown))
        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: spacing) {
                    ForEach(spaces) { space in
                        Button {
                            context.sidebar.selectSpace(space.id)
                        } label: {
                            BrowserSpaceIdentityLabel(space: space, iconSize: 18)
                                .labelStyle(.iconOnly)
                        }
                        .buttonStyle(
                            CrestChromeButtonStyle(
                                controlSize: metrics.controlSize,
                                isSelected: space.id == model.browser.selectedSpaceID)
                        )
                        .help(Text(verbatim: space.settings.name))
                        .id(space.id)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: max(0, shown * (metrics.controlSize.height + spacing) - spacing))
            .onAppear { proxy.scrollTo(model.browser.selectedSpaceID) }
            .onChange(of: model.browser.selectedSpaceID) { _, selected in
                withAnimation(CrestMotion.navigation) { proxy.scrollTo(selected) }
            }
        }
    }

    private var spaceStrip: some View {
        BrowserLayoutSpaceWell(
            browser: model.browser, metrics: context.sidebar.capabilities.spacePickerMetrics,
            selectSpace: context.sidebar.selectSpace
        )
        .modifier(SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: model.browser.shownSpace))
    }

    /// The Space's pinned extensions, which slide with their Space: down a
    /// wide side, those of the Space whose page the piece stands on, or the
    /// shown Space's; across a bar or a row and down a rail, those of each
    /// Space a swipe has in view, paging as pinned tabs do.
    @ViewBuilder private var pinnedExtensions: some View {
        if form == .column {
            if let space = sidebarPage.flatMap({ model.browser.spaceModel($0.assignment.spaceID) })
                ?? model.browser.shownSpace
            {
                extensions(of: space)
            }
        } else {
            BrowserLayoutExtensionPages(model: model, form: form, reach: extensionReach(of:), pins: extensions(of:))
        }
    }

    /// `space`'s pinned extensions, which a locked Space hides. Each runs on
    /// the page of the Space's own shown tab, and only while the Space is
    /// still shown, unlocked, in its own profile, with that page in front.
    @ViewBuilder private func extensions(of space: SpaceModel) -> some View {
        if !context.sidebar.spaceAccess.isLocked(space) {
            let page = context.page(shownIn: space)
            BrowserEngineLayoutExtensions(
                space: space, page: page, browser: model.browser, arrangement: extensionArrangement(on: grid),
                mayAct: mayAct(in: space, on: page))
        }
    }

    /// How far `space`'s pinned extensions reach as they measure
    /// themselves: across a bar or a row, the room the piece's size keeps
    /// while it has any and a cell for each past it; down a rail, a cell
    /// each. None while it has none or is locked.
    private func extensionReach(of space: SpaceModel) -> CGFloat {
        guard !context.sidebar.spaceAccess.isLocked(space) else { return 0 }
        let pins = BrowserEngineLayoutExtensions.pinCount(
            in: space, page: context.page(shownIn: space), browser: model.browser)
        guard pins > 0 else { return 0 }
        return form.isAcross
            ? grid.span(max((pins + lines - 1) / lines, Int(piece.units))) : BrowserLayoutPlan.span(pins)
    }

    /// The editor's picture of the pinned extensions: the shown Space's own
    /// where the window shows them, and a place in each cell of the room its
    /// size keeps that none of them takes. Pins past what it holds grow it,
    /// as they do in the window.
    private var extensionPlaces: some View {
        let pins = context.shownExtensionPins
        let room = BrowserLayoutExtensionRoom(
            arrangement: editorExtensionArrangement, holds: Int(piece.units), pins: pins)
        return room {
            GeometryReader { proxy in
                let width = proxy.size.width
                let arrangement = editorExtensionArrangement(width)
                let taken = (0..<pins).map {
                    arrangement.frame(ofSlot: $0, count: pins, width: width, from: .zero).insetBy(dx: 1, dy: 1)
                }
                let cells = room.cells(width: width)
                ForEach(0..<cells, id: \.self) { index in
                    let frame = arrangement.frame(ofSlot: index, count: cells, width: width, from: .zero)
                    if !taken.contains(where: { $0.intersects(frame) }) {
                        BrowserPinnedTabPlace(cornerRadius: BrowserLayoutPlan.plateRadius)
                            .overlay {
                                Image(systemName: kind.symbol)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.tertiary)
                            }
                            .frame(width: frame.width, height: frame.height)
                            .offset(x: frame.minX, y: frame.minY)
                    }
                }
                if pins > 0, let space = model.browser.shownSpace {
                    BrowserEngineLayoutExtensions(
                        space: space, page: context.page(shownIn: space), browser: model.browser,
                        arrangement: arrangement, mayAct: { false }
                    )
                    .frame(width: width, alignment: .topLeading)
                    .allowsHitTesting(false)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(kind.title))
    }

    /// How the editor stands the pinned extensions in room `width` wide.
    /// Down a side its cell is as wide as the piece's columns, which the
    /// piece measures from its own width.
    private func editorExtensionArrangement(_ width: CGFloat?) -> BrowserPinnedExtensionArrangement {
        guard form == .column, let width else { return extensionArrangement(on: grid) }
        return extensionArrangement(on: BrowserLayoutGrid(width: width + 2 * BrowserLayoutGrid.inset, gap: grid.gap))
    }

    /// How the pinned extensions stand: a cell each, as the line's buttons
    /// are, one line across a bar or a row as long as the piece's size, and
    /// down a side as many to a row as its columns, as many rows as they
    /// fill; down a rail, one cell under another.
    private func extensionArrangement(on grid: BrowserLayoutGrid) -> BrowserPinnedExtensionArrangement {
        let unit = BrowserLayoutPlan.unit
        return BrowserPinnedExtensionArrangement(
            tile: CGSize(width: form.isRail ? unit : grid.column, height: unit),
            spacing: form.isRail ? BrowserLayoutPlan.gutter : grid.gap, wraps: !form.isAcross,
            holds: form.isAcross ? Int(piece.units) : 0,
            alignment: BrowserDeviceAppearanceStore.shared.pinnedExtensionAlignment, lines: lines,
            lineSpacing: lines > 1 ? BrowserLayoutPlan.barLineSpacing : nil)
    }

    /// Whether an action begun now in `space` may still run: asked at the
    /// press and at a menu's choice, against the Space and profile as they
    /// are now, not the Space model, which follows them.
    private func mayAct(in space: SpaceModel, on page: BrowserPage?) -> () -> Bool {
        let spaceID = space.id
        let profileID = space.profileID
        return { [model, sidebar = context.sidebar] in
            guard let shown = model.browser.shownSpace, shown.id == spaceID, shown.profileID == profileID,
                !sidebar.spaceAccess.isLocked(shown)
            else { return false }
            return page.map { $0 === model.pages.activePage } ?? true
        }
    }

    /// The page of `space`'s shown tab, while it is the one in front.
    /// The Library's button. New files pile on it unless the layout places
    /// Downloads, which takes them.
    private var library: some View {
        BrowserSidebarLibraryButton(
            context: context.sidebar, flyout: context.libraryFlyout,
            carriesDownloads: !context.plan.places(.downloads)
        )
        .labelStyle(.iconOnly)
        .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
    }

    /// A button opening the Library on one of its lists, or closing it when
    /// that list shows.
    private func libraryView(_ surface: BrowserUtilitySurface) -> some View {
        let utility = context.sidebar.utilityPresentation
        let isOpen = utility.surface == surface
        return Button(String(localized: surface.title), systemImage: surface.systemImage) {
            if isOpen { utility.dismiss(surface) } else { utility.present(surface) }
        }
        .symbolVariant(isOpen ? .fill : .none)
        .labelStyle(.iconOnly)
        .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
        .help(Text(surface.title))
        .disabled(!model.showsUtilityPane)
    }

    /// The Space manager's button, or its glyph in the editor's picture of
    /// it, where the window's commands don't reach.
    @ViewBuilder private var spaceManager: some View {
        if context.isInEditor {
            glyphButton(kind) {}
        } else {
            BrowserSidebarSpaceManagerButton()
                .labelStyle(.iconOnly)
                .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
        }
    }

    /// The widgets, which show only while they have something to show:
    /// down a wide side as the sidebar's widget deck, and anywhere else as
    /// the front widget's own form, which opens its card. The editor draws
    /// the deck, or its front widget, with what it shows now or a sample.
    @ViewBuilder private var widgets: some View {
        let tabs = BrowserSidebarWidgetTabs(context: context.sidebar, pages: model.pages)
        if form == .column, context.isInEditor {
            BrowserLayoutEditorWidgets(tabs: tabs)
        } else if form == .column {
            if BrowserSidebarWidgetHost.isShown(
                sidebarIsPresented: true, isPrivateBrowsing: model.browser.isPrivateBrowsing)
            {
                BrowserSidebarWidgetHost(
                    capabilities: BrowserSidebarWidgetTabs.capabilities,
                    activateMediaSession: tabs.activate,
                    ownerFaviconData: tabs.faviconData,
                    offersLooks: true
                )
            }
        } else {
            BrowserLayoutWidgetPiece(
                kind: kind, form: form,
                instance: widgetInstance ?? (context.isInEditor ? BrowserLayoutEditorWidgets.sample : nil), tabs: tabs,
                controlSize: metrics.controlSize, cardEdge: railCardEdge, spansRows: spansRows)
        }
    }

    /// Where a rail's widget opens its card: out over the page, as a rail's
    /// folder does. A bar leaves it to the window.
    private var railCardEdge: Edge? {
        guard form.isRail else { return nil }
        let isTrailing =
            context.plan.side(along: .trailing)?.region.items
            .contains { BrowserLayoutPlan.pieces(in: $0).contains { $0.id == piece.id } } == true
        return isTrailing ? .leading : .trailing
    }

    /// The widget in front of the deck, which the piece shows across a bar
    /// or down a rail, and which a private window never shows.
    private var widgetInstance: BrowserSidebarWidgetInstance? {
        guard kind.isConditional, !model.browser.isPrivateBrowsing, let widgetRuntime else { return nil }
        let instances = widgetRuntime.instances(capabilities: BrowserSidebarWidgetTabs.capabilities)
        return instances.first { $0.id == widgetRuntime.carouselSelection } ?? instances.first
    }

    /// Whether the piece is a widget across a bar or down a rail with
    /// nothing to show, outside the editor, which draws it always.
    private var isAbsentWidget: Bool {
        kind.isConditional && form != .column && !context.isInEditor && widgetInstance == nil
    }

    /// Room that moves the window, as the title bar's empty parts do.
    private var flexibleSpace: some View {
        Color.clear
            .frame(minWidth: form.isAcross ? 0 : nil, maxWidth: form.isAcross ? .infinity : nil)
            .frame(minHeight: form.isAcross ? nil : 8, maxHeight: form.isAcross ? nil : .infinity)
            .background { BrowserLayoutChromeSurface(isInEditor: context.isInEditor) }
            .accessibilityHidden(true)
    }

    /// A control as the editor draws it: its glyph where the button stands,
    /// which does nothing of its own there.
    private var controlPicture: some View {
        let symbol =
            kind == .sidebarButton
            ? context.plan.primary?.edge == .trailing ? "sidebar.right" : "sidebar.left" : kind.symbol
        return Label(String(localized: kind.title), systemImage: symbol)
            .labelStyle(.iconOnly)
            .font(kind == .reload ? .system(size: metrics.reloadSymbolPointSize) : nil)
            .foregroundStyle(.primary)
            .frame(width: plate.width, height: plate.height)
    }

    private func glyphButton(_ kind: LayoutPieceKind, action: @escaping () -> Void) -> some View {
        Button(String(localized: kind.title), systemImage: kind.symbol, action: action)
            .labelStyle(.iconOnly)
            // Held in the field, as the field's own buttons draw.
            .font(
                form.isHeld ? .system(size: BrowserTabTrailingControlMetrics.pointer.glyphSize, weight: .medium) : nil
            )
            .foregroundStyle(form.isHeld ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
            .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
            .help(Text(kind.title))
    }
}
