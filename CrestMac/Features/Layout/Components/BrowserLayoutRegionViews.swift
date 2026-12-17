import SwiftUI

/// A side of a customized layout: its pieces down its column, the Space's own
/// pieces in the middle, and its button rows across it.
///
/// The side the sidebar's card holds keeps the Space pager, so the Space's
/// pinned tabs, title and open tabs slide with it as they always have. The
/// side across the window shows the shown Space's.
struct BrowserLayoutSideContent: View {
    // MARK: - Variables

    let side: BrowserLayoutPlan.Side
    let context: BrowserLayoutPieceContext
    /// Whether the side holds the Space pager.
    let holdsPager: Bool
    let tabPromotionNamespace: Namespace.ID

    @Environment(\.spacePagerPresentation) private var inheritedPagerPresentation
    @State private var standalonePagerPresentation = SpacePagerPresentation()
    @State private var sidebarBands = SpaceSidebarBands()
    /// The width the side is given, which may be less than its own.
    @State private var givenWidth: CGFloat?

    private var model: BrowserRootModel { context.model }
    private var spacePagerPresentation: SpacePagerPresentation {
        inheritedPagerPresentation ?? standalonePagerPresentation
    }

    /// The side as it draws: a wide side given too little room for its
    /// rows, as in full screen or a small window's editor, draws as a rail,
    /// so every piece stays in reach.
    private var shown: BrowserLayoutPlan.Side {
        guard !side.isRail, let givenWidth, givenWidth < context.plan.leastWideWidth(of: side) - 0.5 else {
            return side
        }
        return side.narrowed
    }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: shown.isRail ? BrowserLayoutPlan.gutter : 0) {
            ForEach(Array(shown.head.enumerated()), id: \.offset) { index, item in
                BrowserLayoutSideItem(item: item, side: shown, isFirst: index == 0, context: context)
            }
            .zIndex(1)
            spacePieces
            ForEach(Array(shown.foot.enumerated()), id: \.offset) { _, item in
                BrowserLayoutSideItem(item: item, side: shown, isFirst: false, context: context)
            }
        }
        .padding(.bottom, shown.isRail ? BrowserLayoutPlan.gutter : 0)
        // A side that doesn't start with a row of buttons keeps clear of the
        // window's title bar, as a row would.
        .padding(.top, shown.startsWithRow ? 0 : BrowserChromeLayout.sidebarTitlebarHeight)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onGeometryChange(for: CGFloat.self) {
            $0.size.width
        } action: {
            givenWidth = $0
        }
        .modifier(SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: model.browser.shownSpace))
        .modifier(
            SpaceForegroundBlend(
                spaces: context.sidebar.availableSpaces, selectedSpaceID: model.browser.selectedSpaceID)
        )
        .environment(\.spacePagerPresentation, spacePagerPresentation)
        .environment(\.spaceSidebarBands, sidebarBands)
        .environment(\.browserLayoutSpaceParts, BrowserLayoutSpaceParts(pieces: shown.spacePieces))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(shown.region.edge.title))
    }

    @ViewBuilder private var spacePieces: some View {
        if shown.spacePieces.isEmpty {
            Spacer(minLength: 0)
        } else if holdsPager, shown.mountsPager {
            BrowserSidebarSpacePager(context: context.sidebar) { space, isSelected in
                BrowserSidebarSpacePage(
                    space: space,
                    isSelected: isSelected,
                    context: context.sidebar,
                    pages: model.pages,
                    openNewTab: model.openNewTab,
                    commandSurfaceNamespace: context.commandSurfaceNamespace,
                    tabPromotionNamespace: tabPromotionNamespace
                )
                .padding(.top, BrowserTabSelectionGlow.outset)
                .coordinateSpace(.named(SpaceSidebarBands.page))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.spacePagerAddressBand, SpacePagerAddressBand(height: 0, spring: nil))
            .clipped()
            .padding(.top, -BrowserTabSelectionGlow.outset)
        } else {
            VStack(spacing: shown.isRail ? BrowserLayoutPlan.gutter : 4) {
                ForEach(shown.spacePieces) { piece in
                    BrowserLayoutPieceView(
                        piece: piece, form: shown.isRail ? .rail : .column, context: context
                    )
                    .frame(maxHeight: piece.kind == .openTabs ? .infinity : nil)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }
}

/// One item down a side: a piece as wide as the side, or a button row across
/// it, which in a rail stands its buttons one above the other.
struct BrowserLayoutSideItem: View {
    // MARK: - Variables

    let item: LayoutItem
    let side: BrowserLayoutPlan.Side
    /// Whether the item stands first in its side, where the window's buttons
    /// may stand.
    let isFirst: Bool
    let context: BrowserLayoutPieceContext

    // MARK: - Actions - Presentation

    var body: some View {
        if let row = BrowserLayoutPlan.row(item) {
            rowView(row)
        } else if let piece = BrowserLayoutPlan.piece(item) {
            BrowserLayoutPieceView(piece: piece, form: side.isRail ? .rail : .column, context: context)
                .frame(maxHeight: piece.kind == .flexibleSpace ? .infinity : nil)
                .padding(.vertical, piece.kind == .addressField && !side.isRail ? 2 : 0)
        }
    }

    @ViewBuilder private func rowView(_ row: LayoutRow) -> some View {
        if side.isRail {
            VStack(spacing: BrowserLayoutPlan.gutter) {
                ForEach(BrowserLayoutPlan.pieces(in: .layoutRow(row))) { piece in
                    BrowserLayoutPieceView(piece: piece, form: .rail, context: context)
                }
            }
            .padding(.top, isFirst ? BrowserChromeLayout.sidebarTitlebarHeight : 0)
            .frame(maxWidth: .infinity)
        } else {
            BrowserLayoutRow(row: row, form: .row, context: context)
                .padding(.horizontal, BrowserSidebarMetrics.layerInset)
                .frame(height: isFirst ? BrowserChromeLayout.sidebarTitlebarHeight : BrowserLayoutPlan.rowHeight)
                .background { BrowserLayoutChromeSurface(isInEditor: context.isInEditor) }
        }
    }
}

/// A row of pieces across a bar or a side, each as wide as its units or its
/// control, the ones that grow sharing what is left.
struct BrowserLayoutRow: View {
    // MARK: - Variables

    let row: LayoutRow
    let form: BrowserLayoutPieceForm
    let context: BrowserLayoutPieceContext

    /// The pieces the row folded away, which its overflow button offers.
    @State private var folded: Set<UUID> = []

    private static let space = "browser-layout-row"

    // MARK: - Actions - Presentation

    var body: some View {
        let pieces = BrowserLayoutPlan.pieces(in: .layoutRow(row))
        BrowserLayoutRowFit(spacing: BrowserLayoutPlan.gutter, folds: !context.isInEditor) {
            ForEach(pieces) { piece in
                BrowserLayoutPieceView(piece: piece, form: form, context: context)
                    .accessibilityHidden(folded.contains(piece.id))
                    .onGeometryChange(for: Bool.self) { proxy in
                        proxy.frame(in: .named(Self.space)).minX > BrowserLayoutRowFit.foldedOffset / 2
                    } action: { isFolded in
                        if isFolded { folded.insert(piece.id) } else { folded.remove(piece.id) }
                    }
                    // The row reads these only from each piece's outermost
                    // modifiers.
                    .layoutValue(key: BrowserLayoutRowFit.FoldPriority.self, value: Int(piece.kind.foldPriority))
                    .layoutValue(key: BrowserLayoutRowFit.KeepsInView.self, value: context.plan.keepsInView(piece))
                    .layoutValue(
                        key: BrowserLayoutRowFit.FoldsIntoMenu.self, value: BrowserLayoutRowOverflow.offers(piece.kind)
                    )
            }
            if !growsAcross {
                // A row nothing in it grows across leaves its end free to
                // move the window.
                Color.clear
                    .frame(maxWidth: .infinity)
                    .background { BrowserLayoutChromeSurface(isInEditor: context.isInEditor) }
                    .accessibilityHidden(true)
            }
            BrowserLayoutRowOverflow(folded: pieces.filter { folded.contains($0.id) }, context: context)
                .layoutValue(key: BrowserLayoutRowFit.IsOverflow.self, value: true)
        }
        .coordinateSpace(.named(Self.space))
        .frame(maxHeight: .infinity)
        // The editor folds nothing, and its pieces' badges reach past the row.
        .clipShape(Rectangle().inset(by: context.isInEditor ? -60 : 0))
        .modifier(BrowserLayoutEditorRowFrame(row: row, editor: context.editor))
    }

    private var growsAcross: Bool {
        BrowserLayoutPlan.pieces(in: .layoutRow(row)).contains { $0.grows || $0.kind == .flexibleSpace }
    }
}

/// The bars of a customized layout along the page's top and bottom, between
/// the sides, laid over the page's column.
struct BrowserLayoutBarsLayer: View {
    // MARK: - Variables

    let plan: BrowserLayoutPlan
    let context: BrowserLayoutPieceContext

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: 0) {
            if let top = plan.top {
                bar(top)
            }
            Spacer(minLength: 0)
                .allowsHitTesting(false)
            if let bottom = plan.bottom {
                bar(bottom)
            }
        }
        .modifier(
            SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: context.model.browser.shownSpace)
        )
        .modifier(
            SpaceForegroundBlend(
                spaces: context.sidebar.availableSpaces, selectedSpaceID: context.model.browser.selectedSpaceID)
        )
        .environment(\.guardsTitleBarInput, true)
    }

    @ViewBuilder private func bar(_ bar: BrowserLayoutPlan.Bar) -> some View {
        if bar.hides {
            BrowserLayoutHidingBar(bar: bar, context: context)
        } else {
            BrowserLayoutBarView(bar: bar, context: context)
                .frame(height: bar.height)
                .background { BrowserWindowTitleBarSurface() }
        }
    }
}

/// A bar's rows, one above the other.
struct BrowserLayoutBarView: View {
    // MARK: - Variables

    let bar: BrowserLayoutPlan.Bar
    let context: BrowserLayoutPieceContext

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(bar.rows.enumerated()), id: \.element.id) { index, row in
                BrowserLayoutRow(row: row, form: .bar, context: context)
                    .padding(.horizontal, BrowserLayoutPlan.gutter + 2)
                    .frame(height: bar.height(ofRow: index))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(bar.region.edge.title))
    }
}

/// Tells the layout editor where a row stands, so a piece dragged over it
/// lands in it.
struct BrowserLayoutEditorRowFrame: ViewModifier {
    // MARK: - Variables

    let row: LayoutRow
    let editor: BrowserLayoutEditorContext?

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        if let editor {
            content.onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .named(BrowserLayoutEditorView.space))
            } action: { frame in
                editor.session.frames.rows[row.id] = frame
            }
        } else {
            content
        }
    }
}

/// Which of the Space's own pieces a customized side shows in its pager,
/// and in what order. Nil keeps today's sidebar.
struct BrowserLayoutSpaceParts: Equatable {
    // MARK: - Variables

    let kinds: [LayoutPieceKind]

    // MARK: - Initializers

    init(pieces: [LayoutPiece]) {
        kinds = pieces.map(\.kind)
    }

    // MARK: - Actions - Reading

    func shows(_ kind: LayoutPieceKind) -> Bool {
        kinds.contains(kind)
    }
}

extension EnvironmentValues {
    @Entry var browserLayoutSpaceParts: BrowserLayoutSpaceParts?
}

/// Gives a region of a customized layout what its pieces draw from, and
/// draws the Library's flyout out of the Library button wherever the region
/// holds it.
struct BrowserLayoutRegionContent<Content: View>: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let context: BrowserSidebarContext
    let plan: BrowserLayoutPlan
    let windowControls: BrowserWindowControlsAnchor
    let commandSurfaceNamespace: Namespace.ID
    /// Hears when the Library's flyout shows or goes.
    var flyoutChanged: ((Bool) -> Void)? = nil
    @ViewBuilder let content: (BrowserLayoutPieceContext) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var libraryFlyout = BrowserSidebarLibraryFlyoutPresentation()

    // MARK: - Actions - Presentation

    var body: some View {
        content(
            BrowserLayoutPieceContext(
                model: model, sidebar: context, plan: plan, windowControls: windowControls,
                commandSurfaceNamespace: commandSurfaceNamespace, libraryFlyout: libraryFlyout)
        )
        .overlayPreferenceValue(BrowserSidebarLibraryFlyout.CornerAnchor.self) { anchor in
            if let anchor {
                GeometryReader { proxy in
                    BrowserSidebarLibraryCornerLayer(
                        context: context, corner: proxy[anchor], space: proxy.size, presentation: libraryFlyout)
                }
            }
        }
        .animation(CrestMotion.utilityFanReveal.unlessReducingMotion(reduceMotion), value: libraryFlyout.isShown)
        .onChange(of: context.utilityPresentation.surface != nil) { _, isOpen in
            if isOpen { libraryFlyout.dismiss() }
        }
        .onChange(of: libraryFlyout.isShown) { _, isShown in flyoutChanged?(isShown) }
        .onDisappear { if libraryFlyout.isShown { flyoutChanged?(false) } }
    }
}
