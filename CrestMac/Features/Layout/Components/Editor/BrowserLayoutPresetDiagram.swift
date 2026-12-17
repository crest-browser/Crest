import SwiftUI

/// A small picture of the window a layout makes: its sides, its bars and
/// the page between them, each in proportion, with a mark for what each
/// holds, so the address field, the tabs and the buttons read where they
/// stand.
struct BrowserLayoutPresetDiagram: View {
    // MARK: - Static Variables

    /// The window width the picture stands for, which a side's width is a
    /// share of.
    private static let windowWidth: CGFloat = 1280
    /// How tall each bar row draws, of the picture's height.
    private static let rowShare: CGFloat = 0.12
    /// The thickness of a mark's line.
    private static let stroke: CGFloat = 2.5

    // MARK: - Variables

    let layout: DeviceLayout

    // MARK: - Actions - Presentation

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let plan = BrowserLayoutPlan(editing: layout)
            let leading = plan.primary?.edge == .leading ? plan.primary : plan.secondary
            let trailing = plan.primary?.edge == .trailing ? plan.primary : plan.secondary
            HStack(spacing: 0) {
                if let leading { side(leading, in: size) }
                VStack(spacing: 0) {
                    if let top = plan.top { bar(top, in: size) }
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(CrestBrandPalette.paper)
                        .padding(2.5)
                    if let bottom = plan.bottom { bar(bottom, in: size) }
                }
                if let trailing { side(trailing, in: size) }
            }
            .overlay(alignment: .topLeading) { lights }
            .background(CrestColor.selection)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline)
            }
        }
        .aspectRatio(16 / 10, contentMode: .fit)
        .accessibilityHidden(true)
    }

    /// A side, as wide as its share of the window: its items down it, or a
    /// rail's icons.
    private func side(_ side: BrowserLayoutPlan.Side, in size: CGSize) -> some View {
        let width = max(8, CGFloat(side.region.extent) / Self.windowWidth * size.width)
        return VStack(alignment: .leading, spacing: 2.5) {
            ForEach(BrowserLayoutPlan.placed(Array(side.region.items.prefix(6)))) { placed in
                if let row = BrowserLayoutPlan.row(placed.item) {
                    marks(of: row).frame(height: Self.stroke + 1)
                } else if let piece = BrowserLayoutPlan.pieces(in: placed.item).first {
                    columnMark(piece.kind, isRail: side.isRail)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 10)
        .padding(.horizontal, 3)
        .frame(width: width)
    }

    /// A bar, a band of rows across the page's top or bottom.
    private func bar(_ bar: BrowserLayoutPlan.Bar, in size: CGSize) -> some View {
        VStack(spacing: 0) {
            ForEach(bar.rows) { row in
                marks(of: row)
                    .padding(.horizontal, 3)
                    .frame(height: size.height * Self.rowShare)
            }
        }
    }

    /// The pieces of a row, side by side.
    private func marks(of row: LayoutRow) -> some View {
        HStack(spacing: 2) {
            ForEach(BrowserLayoutPlan.pieces(in: .layoutRow(row)), id: \.id) { piece in
                rowMark(piece.kind)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// A piece across a row: the field and the tabs as long marks, a gap
    /// for room, and a button as a dot.
    @ViewBuilder private func rowMark(_ kind: LayoutPieceKind) -> some View {
        if kind == .flexibleSpace {
            Spacer(minLength: 2)
        } else if kind == .windowButtons {
            Color.clear.frame(width: 12, height: Self.stroke)
        } else if kind == .addressField {
            Capsule().fill(CrestColor.selectedBorder)
                .frame(minWidth: 8, maxWidth: 34).frame(height: Self.stroke + 1)
        } else if kind == .openTabs {
            HStack(spacing: 1.5) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 1).fill(CrestColor.selectedBorder).frame(height: Self.stroke + 1)
                }
            }
            .frame(minWidth: 10, maxWidth: .infinity)
        } else {
            Circle().fill(CrestColor.selectedBorder).frame(width: Self.stroke, height: Self.stroke)
        }
    }

    /// A piece down a side: the field and the title as lines, the pinned
    /// tabs as tiles, the tabs as a list, and anything else as a dot, as a
    /// rail draws all of them.
    @ViewBuilder private func columnMark(_ kind: LayoutPieceKind, isRail: Bool) -> some View {
        if isRail || kind.isConditional || kind == .flexibleSpace {
            Circle().fill(CrestColor.selectedBorder).frame(width: Self.stroke, height: Self.stroke)
                .frame(maxWidth: .infinity)
        } else if kind == .pinnedTabs {
            HStack(spacing: 1.5) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 1).fill(CrestColor.selectedBorder).frame(height: 4)
                }
            }
        } else if kind == .openTabs {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(0..<4, id: \.self) { index in
                    Capsule().fill(CrestColor.selectedBorder)
                        .frame(height: Self.stroke)
                        .padding(.trailing, index.isMultiple(of: 2) ? 1 : 5)
                }
            }
        } else if kind == .spaceTitle {
            Capsule().fill(CrestColor.selectedBorder).frame(height: Self.stroke).padding(.trailing, 7)
        } else {
            Capsule().fill(CrestColor.selectedBorder).frame(height: Self.stroke + 1)
        }
    }

    /// The window's buttons in its top corner.
    private var lights: some View {
        HStack(spacing: 1.5) {
            ForEach(0..<3, id: \.self) { _ in
                Circle().fill(CrestColor.selectedBorder).frame(width: 3, height: 3)
            }
        }
        .padding(4)
    }
}
