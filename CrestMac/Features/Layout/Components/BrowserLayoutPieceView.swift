import SwiftUI

/// What every piece of a customized layout draws from: the window, its
/// sidebar's context, and the window's buttons.
struct BrowserLayoutPieceContext {
    // MARK: - Variables

    let model: BrowserRootModel
    let sidebar: BrowserSidebarContext
    let plan: BrowserLayoutPlan
    let windowControls: BrowserWindowControlsAnchor
    let commandSurfaceNamespace: Namespace.ID
    let libraryFlyout: BrowserSidebarLibraryFlyoutPresentation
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

    /// Whether the shown Space is locked, so nothing of its browsing shows.
    @MainActor var isShownSpaceLocked: Bool {
        guard let space = model.browser.shownSpace else { return false }
        return sidebar.spaceAccess.isLocked(space)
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

    // MARK: - Variables

    /// Whether the piece lies along a row rather than down a column.
    let isAcross: Bool
    /// Whether the piece draws as an icon in a rail.
    let isRail: Bool
    /// Whether the piece stands in a side.
    let isInSide: Bool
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

    private var model: BrowserRootModel { context.model }
    private var kind: LayoutPieceKind { piece.kind }

    // MARK: - Actions - Presentation

    var body: some View {
        if let editor = context.editor {
            // A widget down a side rests on the card its stack shares.
            BrowserLayoutEditablePiece(
                piece: piece, form: form, editor: editor, isPlated: !(kind.isConditional && form == .column)
            ) { sized }
        } else {
            sized
        }
    }

    private var sized: some View {
        content
            .frame(width: unitsWidth == nil ? fixedWidth : nil, height: fixedHeight)
            .frame(minWidth: leastWidth, maxWidth: growsAcross ? .infinity : unitsWidth)
    }

    /// The width a piece sized in grid units draws at while its row has room;
    /// a narrow row may draw it as narrow as the piece's least width.
    private var unitsWidth: CGFloat? {
        guard kind.controlWidth == nil, kind.minimumWidth > 0, let fixedWidth, CGFloat(kind.minimumWidth) < fixedWidth
        else { return nil }
        return fixedWidth
    }

    private var leastWidth: CGFloat? {
        growsAcross || unitsWidth != nil ? CGFloat(kind.minimumWidth) : nil
    }

    @ViewBuilder private var content: some View {
        if context.isInEditor, standsInForContent {
            BrowserLayoutPiecePlaceholder(kind: kind, form: form)
        } else if context.isInEditor, kind == .addressField || kind == .siteControls {
            BrowserLayoutFieldStandIn(kind: kind, form: form)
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
        } else if kind == .pinnedTabs || kind == .openTabs, context.isShownSpaceLocked {
            BrowserLayoutBrowsingStandIn(kind: kind, form: form, isLocked: true)
        } else if context.isInEditor, form == .column, kind.isPerSpace {
            BrowserLayoutSpacePicture(piece: piece, context: context)
        } else if kind == .pinnedTabs {
            BrowserLayoutPinStrip(model: model, form: form)
        } else if kind == .spaceTitle {
            spaceTitle
        } else if kind == .openTabs {
            BrowserLayoutTabStrip(model: model, form: form)
        } else if kind == .spaceSwitcher {
            spaceSwitcher
        } else if kind == .pinnedExtensions {
            pinnedExtensions
        } else if kind == .newTab {
            glyphButton(kind, action: model.openNewTab)
        } else if kind == .library {
            library
        } else if kind == .downloads {
            glyphButton(kind) { context.sidebar.utilityPresentation.present(.downloads) }
                .disabled(!model.showsUtilityPane)
        } else if kind == .share {
            glyphButton(kind) { model.pages.activePage?.sharePage() }
                .disabled(model.pages.activePage == nil)
        } else if kind == .nowPlaying || kind == .softwareUpdate {
            widgets
        } else {
            flexibleSpace
        }
    }

    /// Whether the editor draws the piece as a placeholder: one that shows
    /// only while it has something to show, or room that holds nothing.
    private var standsInForContent: Bool {
        kind.isConditional || kind == .pinnedExtensions || kind == .flexibleSpace
    }

    // MARK: - Actions - Size

    /// Whether the piece takes the room its row has left.
    private var growsAcross: Bool {
        form.isAcross && (piece.grows || kind == .flexibleSpace) && kind.controlWidth == nil
    }

    private var fixedWidth: CGFloat? {
        if form.isRail { return nil }
        if let width = kind.controlWidth { return form.isAcross || kind == .windowButtons ? CGFloat(width) : nil }
        guard form.isAcross, !growsAcross else { return nil }
        let units = CGFloat(max(1, piece.units))
        return units * BrowserLayoutPlan.unit + (units - 1) * BrowserLayoutPlan.gutter
    }

    private var fixedHeight: CGFloat? {
        kind == .windowButtons && !form.isAcross ? BrowserChromeLayout.sidebarTitlebarHeight : nil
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

    /// The room the window's own buttons stand in. They are AppKit's, so a
    /// marker along the room's top tells the window where to put them.
    private var windowButtonsRoom: some View {
        Color.clear
            .frame(maxHeight: .infinity)
            .overlay(alignment: .top) {
                BrowserWindowControlsAnchorMarker(anchor: context.windowControls)
                    .frame(maxWidth: .infinity)
                    .frame(height: 1)
                    .allowsHitTesting(false)
            }
            .background { BrowserWindowTitleBarSurface() }
            .accessibilityHidden(true)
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
            .buttonStyle(CrestChromeButtonStyle(controlSize: metrics.controlSize))
    }

    private var reloadControl: some View {
        let port = navigationPort
        return BrowserReloadControl(
            isLoading: port.isLoading(),
            isDeveloperMode: port.activeURL()?.isLocalDevelopmentAddress == true,
            reloadOrStop: port.reloadOrStop,
            reload: port.reload,
            reloadFromOrigin: port.reloadFromOrigin,
            clearCookiesAndReload: port.clearCookiesAndReload,
            isEnabled: port.hasActivePage(),
            reloadControlSize: metrics.controlSize,
            menuControlSize: metrics.reloadMenuControlSize,
            symbolPointSize: metrics.reloadSymbolPointSize
        )
        .labelStyle(.iconOnly)
        .buttonStyle(CrestChromeButtonStyle(controlSize: metrics.controlSize))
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
        .buttonStyle(CrestChromeButtonStyle(controlSize: metrics.controlSize))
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
            } else {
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
                    horizontalInset: form.isAcross ? 0 : BrowserSidebarMetrics.layerInset,
                    // A Site Controls piece of its own takes the page's
                    // prompts; the field keeps its other buttons.
                    showsSiteControlButton: !context.plan.showsSiteControlsAlone
                )
                .modifier(SurfaceToneAppearance())
                .environment(\.guardsTitleBarInput, false)
            }
        }
    }

    @ViewBuilder private var spaceTitle: some View {
        if let space = model.browser.shownSpace {
            if form.isRail {
                BrowserSpaceIdentityLabel(space: space, iconSize: 18)
                    .labelStyle(.iconOnly)
            } else {
                BrowserSpaceIdentityLabel(space: space, title: space.settings.name, iconSize: 16)
                    .font(.headline)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, form.isAcross ? 0 : BrowserSidebarMetrics.layerInset + 6)
                    .frame(height: BrowserLayoutPlan.rowHeight - 8)
            }
        }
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
        BrowserSpaceSwitcher(
            browser: model.browser,
            downloadCenter: context.sidebar.pageAccess.downloadCenter,
            capabilities: context.sidebar.capabilities,
            selectSpace: context.sidebar.selectSpace
        )
        .modifier(SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: model.browser.shownSpace))
    }

    /// The shown Space's pinned extensions, which a locked Space hides. Each
    /// runs on the page of the Space's own shown tab, and only while the
    /// Space is still shown, unlocked, in its own profile, with that page in
    /// front.
    @ViewBuilder private var pinnedExtensions: some View {
        if let space = model.browser.shownSpace, !context.isShownSpaceLocked {
            let page = spacePage(space)
            if form.isAcross {
                BrowserEngineToolbarAccessory(
                    page: page, space: space, browser: model.browser, mayAct: mayAct(in: space, on: page))
            } else {
                BrowserEngineSidebarAccessory(
                    space: space, browser: model.browser, pages: model.pages, mayAct: mayAct(in: space, on: page))
            }
        }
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
    private func spacePage(_ space: SpaceModel) -> BrowserPage? {
        guard let tabID = model.browser.selectedTabID(in: space.id) else { return nil }
        return model.pages.activePage(
            matching: BrowserTabRuntimeAssignment(tabID: tabID, spaceID: space.id, profileID: space.profileID))
    }

    private var library: some View {
        BrowserSidebarLibraryButton(context: context.sidebar, flyout: context.libraryFlyout)
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle(controlSize: metrics.controlSize))
    }

    /// Now Playing and Software Update, which show only while they have
    /// something to show, in the sidebar's widget deck.
    @ViewBuilder private var widgets: some View {
        if form.isInSide, !form.isRail,
            BrowserSidebarWidgetHost.isShown(
                sidebarIsPresented: true, isPrivateBrowsing: model.browser.isPrivateBrowsing)
        {
            BrowserSidebarWidgetHost(
                capabilities: [.persistentSidebar, .mediaSessions, .directSoftwareUpdates],
                activateMediaSession: { _ in },
                ownerFaviconData: { _ in nil }
            )
        }
    }

    /// Room that moves the window, as the title bar's empty parts do.
    private var flexibleSpace: some View {
        Color.clear
            .frame(minWidth: form.isAcross ? 0 : nil, maxWidth: form.isAcross ? .infinity : nil)
            .frame(minHeight: form.isAcross ? nil : 8, maxHeight: form.isAcross ? nil : .infinity)
            .background { BrowserLayoutChromeSurface(isInEditor: context.isInEditor) }
            .accessibilityHidden(true)
    }

    private func glyphButton(_ kind: LayoutPieceKind, action: @escaping () -> Void) -> some View {
        Button(String(localized: kind.title), systemImage: kind.symbol, action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle(controlSize: metrics.controlSize))
            .help(Text(kind.title))
    }
}
