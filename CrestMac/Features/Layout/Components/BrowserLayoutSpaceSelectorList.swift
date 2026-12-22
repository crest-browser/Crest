import SwiftUI

/// The Space Selector's list: the control's own plate grown into every Space
/// to pick from, drawn over the region that holds the Selector.
///
/// Where the plate stands once grown, and how tall its rows, is the core's
/// Space Selector's to say: toward the free room, its header the control's
/// own row, which stays put, or beside a rail, level with the cell. The
/// Spaces list in the Space Manager's order, a primary Space's Sub-Spaces
/// set in under it. The rows come in after the plate, nearest the
/// control first, and fade before it folds back.
struct BrowserLayoutSpaceSelectorList: View {
    // MARK: - Types

    /// A row of the list: a Space, set in when it is a Sub-Space.
    private struct Row: Identifiable {
        let space: BrowserSpaceIdentity
        let isSubSpace: Bool

        var id: UUID { space.id }
    }

    // MARK: - Static Variables

    static let rowCrestSize: CGFloat = 18
    /// How far a Sub-Space's row stands in under its primary.
    static let subSpaceIndent: CGFloat = 14
    /// How far a row comes from as it settles into place.
    static let settleDistance: CGFloat = 10

    // MARK: - Variables

    let browser: BrowserStore
    let presentation: BrowserLayoutPlatePresentation
    /// The closed control's frame and form, in the space the list is laid
    /// out in.
    let control: CGRect
    let form: BrowserLayoutPieceForm
    /// The size of the space the list is laid out in, and whether it stands
    /// against the window's leading edge, so a rail's list opens away from it.
    let space: CGSize
    /// Where that space stands in the window.
    let region: CGRect
    let standsAtLeadingEdge: Bool
    let selectSpace: (UUID) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var selection
    @State private var isGrown = false
    @State private var showsRows = false

    private var shown: BrowserSpaceIdentity? {
        browser.shownSpace.map(BrowserSpaceIdentity.init(space:))
    }

    /// The Spaces in the Space Manager's order, each primary's Sub-Spaces
    /// set in under it.
    private var rows: [Row] {
        browser.availableSpaces.map {
            Row(space: BrowserSpaceIdentity(space: $0), isSubSpace: browser.isSubSpace($0))
        }
    }

    // MARK: - Actions - Drawing

    var body: some View {
        let rows = rows
        let list = opening(spaces: rows.count)
        let open = list.frame.rect
        let frame = isGrown || reduceMotion ? open : control
        ZStack(alignment: .topLeading) {
            plate(rows: rows, list: list)
                // The rows keep their places as the plate uncovers them.
                .offset(x: open.minX - frame.minX)
                .frame(
                    width: frame.width, height: frame.height, alignment: list.growsUp ? .bottomLeading : .topLeading)
                .clipShape(BrowserLayoutSpaceSelector.fieldShape)
                .modifier(BrowserLayoutPlateSurface(isGrown: isGrown))
                .opacity(reduceMotion && !isGrown ? 0 : 1)
                .position(x: frame.midX, y: frame.midY)
        }
        .frame(width: space.width, height: space.height, alignment: .topLeading)
        .animation(plateAnimation, value: isGrown)
        .onChange(of: open, initial: true) { _, open in
            presentation.plateFrame = open.offsetBy(dx: region.minX, dy: region.minY)
        }
        .onAppear {
            isGrown = presentation.phase.isGrown
            showsRows = presentation.phase.showsRows
        }
        .onChange(of: presentation.phase) { _, phase in
            isGrown = phase.isGrown
            showsRows = phase.showsRows
        }
        .onChange(of: browser.selectedSpaceID) { _, _ in
            // A Space shown from elsewhere closes the list.
            if presentation.isOpen { presentation.close() }
        }
    }

    private var plateAnimation: Animation {
        reduceMotion ? CrestMotion.reducedMotionFade : CrestMotion.plateMorph
    }

    /// The header, the hairline and the rows, laid out at the list's full
    /// size, so the plate uncovers them as it grows.
    private func plate(rows: [Row], list: LayoutSpaceList) -> some View {
        VStack(spacing: 0) {
            if list.growsUp {
                self.list(rows: rows, list: list)
                Divider()
                header(height: list.headerHeight)
            } else {
                header(height: list.headerHeight)
                Divider()
                self.list(rows: rows, list: list)
            }
        }
        .frame(width: list.frame.width, height: list.frame.height)
    }

    /// The control's row, `height` tall: the shown Space and the chevron,
    /// where the control stands.
    private func header(height: CGFloat) -> some View {
        Button(action: presentation.close) {
            HStack(spacing: 0) {
                if let shown {
                    HStack(
                        spacing: BrowserLayoutSpaceSelector.nameInset - BrowserLayoutSpaceSelector.crestInset
                            - BrowserLayoutSpaceSelector.crestSize
                    ) {
                        BrowserSpaceSymbolArtwork(
                            identity: shown, size: BrowserLayoutSpaceSelector.crestSize, lockSize: 5)
                        Text(shown.name)
                            .font(CrestTypography.label)
                            .lineLimit(1)
                    }
                    .padding(.leading, BrowserLayoutSpaceSelector.crestInset)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(CrestTypography.compactControlGlyph)
                    .imageScale(.small)
                    .foregroundStyle(.secondary)
                    .padding(.trailing, BrowserLayoutSpaceSelector.chevronInset)
            }
            .frame(height: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // It stands over the control, so a press on it is the control's.
        .modifier(
            BrowserLayoutPlatePress(
                presentation: presentation, frame: presentation.controlFrame, form: form, select: selectSpace))
    }

    /// Every Space, as `list` stands them, scrolling where they outgrow the
    /// room.
    private func list(rows: [Row], list: LayoutSpaceList) -> some View {
        ScrollViewReader { reader in
            ScrollView(.vertical) {
                VStack(spacing: list.rowGap) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        rowButton(row, order: list.growsUp ? rows.count - 1 - index : index, in: list)
                    }
                }
                .padding(list.inset)
            }
            .scrollIndicators(.never)
            .scrollDisabled(list.rowsHeight >= list.contentHeight)
            .frame(height: list.rowsHeight)
            .onAppear {
                if let id = shown?.id { reader.scrollTo(id, anchor: .center) }
            }
        }
    }

    /// One Space's row, coming in `order` rows from the control, as `list`
    /// stands it. It lights as the pointer is over it, and as a press from
    /// the control is.
    private func rowButton(_ row: Row, order: Int, in list: LayoutSpaceList) -> some View {
        let isSelected = row.id == (presentation.pickedID ?? shown?.id)
        let isTracked = presentation.trackedID == row.id
        return Button {
            presentation.pick(row.id, select: selectSpace)
        } label: {
            HStack(spacing: 10) {
                BrowserSpaceSymbolArtwork(identity: row.space, size: Self.rowCrestSize, lockSize: 5)
                    .frame(width: Self.rowCrestSize, height: Self.rowCrestSize)
                Text(row.space.name)
                    .font(CrestTypography.label)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.leading, (row.isSubSpace ? Self.subSpaceIndent : 0) + 5)
            .frame(height: list.rowHeight)
            .contentShape(Rectangle())
            .crestHoverSurface(cornerRadius: CrestRadius.compact)
            .background {
                if isTracked {
                    RoundedRectangle(cornerRadius: CrestRadius.compact, style: .continuous).fill(CrestColor.hover)
                }
            }
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: CrestRadius.compact, style: .continuous)
                        .fill(CrestColor.selection)
                        .matchedGeometryEffect(id: "selection", in: selection)
                }
            }
        }
        .buttonStyle(.plain)
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: { frame in
            presentation.rowFrames[row.id] = frame
        }
        .id(row.id)
        .opacity(showsRows ? 1 : 0)
        .offset(y: showsRows || reduceMotion ? 0 : (list.growsUp ? Self.settleDistance : -Self.settleDistance))
        .animation(
            showsRows
                ? (reduceMotion ? CrestMotion.reducedMotionFade : CrestMotion.plateRowIn(order + 2))
                : CrestMotion.plateRowsOut,
            value: showsRows
        )
        .animation(CrestMotion.plateSelection.unlessReducingMotion(reduceMotion), value: presentation.pickedID)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Actions - Sizing

    /// Where the core's Space Selector stands the list of `spaces` Spaces
    /// once grown out of the control, or the control alone where the core
    /// can't say.
    private func opening(spaces: Int) -> LayoutSpaceList {
        let facts = LayoutSpaceListFacts(
            control: LayoutFrame(control), form: form.layoutForm, inBar: form.isAcross && !form.isInSide,
            width: space.width, height: space.height, opensTrailing: standsAtLeadingEdge, spaces: spaces)
        return (try? browser.core.query(OpenSpaceList(facts: facts)))
            ?? LayoutSpaceList(
                frame: LayoutFrame(control), growsUp: false, headerHeight: control.height, hairline: 0, rowsHeight: 0,
                contentHeight: 0, rowHeight: 0, rowGap: 0, inset: 0)
    }
}
