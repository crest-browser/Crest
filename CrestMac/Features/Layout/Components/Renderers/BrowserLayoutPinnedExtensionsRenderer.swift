import SwiftUI

/// The Space's pinned extensions, a cell each, which slide with their Space
/// and run on the page of its shown tab. The editor draws the shown Space's
/// own and a place in each cell of the room the piece's size keeps.
struct BrowserLayoutPinnedExtensionsRenderer: BrowserLayoutComponentRenderer {
    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    /// The Space whose sidebar page the piece stands on, where it does.
    @Environment(\.sidebarSpacePresentation) private var sidebarPage

    private var model: BrowserRootModel { slot.context.model }
    private var context: BrowserLayoutPieceContext { slot.context }
    private var piece: LayoutPiece { slot.piece }
    private var kind: LayoutPieceKind { slot.piece.kind }
    private var form: BrowserLayoutPieceForm { slot.form }
    private var grid: BrowserLayoutGrid { slot.grid }
    private var lines: Int { slot.lines }

    // MARK: - Actions - Presentation

    var body: some View {
        if context.isInEditor {
            extensionPlaces
        } else {
            pinnedExtensions
        }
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

    // MARK: - Actions - Outside a Piece

    /// Where the extensions hold in the room their piece keeps: to the
    /// middle or to a side. Down a rail there is no side to hold to.
    @ViewBuilder static func settings(_ editing: BrowserLayoutPieceSettings) -> some View {
        if editing.form?.isRail != true {
            let appearance = editing.appearance
            BrowserLayoutSettingsSection(title: "Alignment") {
                Picker(
                    "Alignment",
                    selection: Binding(
                        get: { appearance.pinnedExtensionAlignment },
                        set: { appearance.pinnedExtensionAlignment = $0 })
                ) {
                    ForEach(PinnedExtensionAlignment.all, id: \.self) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
    }

    /// The extensions the person pinned in the shown Space, as the bar draws
    /// them, after their symbol, which stands alone where none are pinned or
    /// the engine runs none.
    static func picture(_ picture: BrowserLayoutComponentPicture) -> some View {
        HStack(spacing: CrestSpacing.extraSmall) {
            BrowserLayoutComponentGlyph(kind: picture.kind)
            if let space = picture.pieces.model.browser.shownSpace {
                BrowserEngineToolbarAccessory(page: nil, space: space, browser: picture.pieces.model.browser) { false }
                    .fixedSize()
            }
        }
        .padding(.horizontal, CrestSpacing.small)
    }
}
