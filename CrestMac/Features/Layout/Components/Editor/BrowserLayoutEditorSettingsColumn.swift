import SwiftUI

/// The layout editor's settings column, on the Space's colours: what the
/// editor has picked, under its name and where it stands, with its sizes
/// and its own settings, or with nothing picked, the layout's own: its
/// spacing, its corners, and each side and bar it opens.
struct BrowserLayoutEditorSettingsColumn: View {
    // MARK: - Static Variables

    static let width: CGFloat = 320
    /// The plate the header's symbol stands on.
    private static let plate: CGFloat = 40
    /// The room between the column's sections.
    private static let sectionSpacing: CGFloat = 20

    // MARK: - Variables

    let model: BrowserRootModel
    let session: BrowserLayoutEditorSession

    private var appearance: BrowserDeviceAppearanceStore { .shared }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(alignment: .leading, spacing: Self.sectionSpacing) {
            if let shown = session.shown {
                content(shown)
            }
        }
        .frame(width: Self.width, alignment: .topLeading)
        .controlSize(.large)
    }

    /// The settings of what is picked, or the layout's own while what was
    /// picked is gone.
    @ViewBuilder
    private func content(_ shown: DeviceLayout) -> some View {
        let plan = BrowserLayoutPlan(editing: shown)
        switch session.selected {
        case .piece(let id):
            if let place = BrowserLayoutEdit.place(of: id, in: shown) {
                piece(place)
            } else {
                layout(shown, plan: plan)
            }
        case .region(let edge):
            if let side = plan.side(along: edge) {
                self.side(side, plan: plan)
            } else if let bar = plan.bar(along: edge) {
                self.bar(bar)
            } else {
                layout(shown, plan: plan)
            }
        case .corner(let corner):
            if plan.side(along: corner.side) != nil, plan.bar(along: corner.bar) != nil {
                self.corner(corner, owner: plan.corner(corner).owner)
            } else {
                layout(shown, plan: plan)
            }
        case nil:
            layout(shown, plan: plan)
        }
    }

    // MARK: - Actions - The Layout

    private func layout(_ shown: DeviceLayout, plan: BrowserLayoutPlan) -> some View {
        Group {
            header(
                symbol: "rectangle.3.group", title: "This Layout",
                detail: shown.isCustomized ? Text("Arranged by you") : Text("The default layout"))
            section("Spacing") {
                Picker("Spacing", selection: spacing) {
                    ForEach(BrowserSidebarSpacing.all) { spacing in
                        Text(spacing.title).tag(spacing)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            section("Corners") {
                Picker("Corners", selection: corners) {
                    ForEach(CornerRadiusPreset.all, id: \.self) { preset in
                        Text(preset.title).tag(Optional(preset))
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            section("Sides and Bars") {
                VStack(spacing: CrestSpacing.small) {
                    ForEach(regions(of: plan), id: \.edge.tag) { region in
                        BrowserLayoutEditorRegionRow(edge: region.edge, readout: region.readout, height: Self.plate) {
                            session.selected = .region(region.edge)
                        }
                    }
                }
                note("Drag a component onto an edge of the window to open another side or a bar.")
            }
            Divider()
            note("Click a piece, a side or a bar to size it and change how it looks.")
        }
    }

    // MARK: - Actions - A Piece

    @ViewBuilder
    private func piece(_ place: BrowserLayoutEdit.Place) -> some View {
        let piece = place.piece
        let span = session.frames.placement(of: piece.id)?.span
        header(symbol: piece.kind.symbol, title: piece.kind.title, detail: Text(place.holder))
        if piece.kind.controlUnits == nil, let span, span.maximum > span.minimum {
            section("Size", readout: piece.grows ? String(localized: "Grows") : "\(piece.units)") {
                Picker("Size", selection: units(of: piece)) {
                    ForEach(span.minimum...span.maximum, id: \.self) { units in
                        Text("\(units)").tag(units)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        if piece.kind.controlUnits == nil, let span, span.grows {
            option(
                "Grow", note: "Takes a share of the room the other pieces leave.",
                isOn: Binding(
                    get: { piece.grows },
                    set: { session.resize(piece, units: piece.units, grows: $0) }))
        }
        if piece.kind.isRequired {
            note(Text("Every layout has \(Text(piece.kind.title)), so it can’t be removed."))
        } else {
            Button(role: .destructive) {
                session.remove(piece)
                session.selected = nil
            } label: {
                Label("Remove from Layout", systemImage: "minus.circle")
            }
            .buttonStyle(.crestDestructive(tint: CrestColor.danger))
            .fixedSize()
        }
    }

    // MARK: - Actions - A Side, a Bar or a Corner

    @ViewBuilder
    private func side(_ side: BrowserLayoutPlan.Side, plan: BrowserLayoutPlan) -> some View {
        let edge = side.region.edge
        header(symbol: edge.symbol, title: edge.title, detail: Text(verbatim: readout(of: side, in: plan)))
        section("Width") {
            note("Drag its handle. Its columns follow the width; narrow enough, it becomes a rail.")
        }
        section("Edge") {
            Picker("Edge", selection: Binding(get: { edge }, set: { if $0 != edge { session.mirror() } })) {
                ForEach(LayoutEdge.all.filter(\.isSide), id: \.self) { edge in
                    Text(edge.title).tag(edge)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        option(
            "Hide Until Pointed At", note: "Slides in over the page from the window’s edge.",
            isOn: autoHides(of: side.region))
    }

    @ViewBuilder
    private func bar(_ bar: BrowserLayoutPlan.Bar) -> some View {
        let edge = bar.region.edge
        let holdsWindowButtons = BrowserLayoutPlan.startsWithWindowButtons(bar.region.items)
        header(symbol: edge.symbol, title: edge.title, detail: Text(verbatim: readout(of: bar)))
        note("Pieces past its end fold into More.")
        option(
            "Hide Until Pointed At",
            note: holdsWindowButtons
                ? "Not while it holds the window’s buttons." : "Slides in over the page from the window’s edge.",
            isOn: autoHides(of: bar.region)
        )
        .disabled(holdsWindowButtons)
    }

    @ViewBuilder
    private func corner(_ corner: LayoutCorner, owner: LayoutCornerOwner) -> some View {
        header(
            symbol: corner.symbol, title: corner.title,
            detail: Text("Where the \(Text(corner.side.title)) meets the \(Text(corner.bar.title))"))
        section("Belongs To") {
            Picker("Belongs To", selection: Binding(get: { owner }, set: { session.give(corner, to: $0) })) {
                ForEach(LayoutCornerOwner.all, id: \.self) { owner in
                    Text(verbatim: BrowserLayoutEditorCornerHandle.title(of: owner, at: corner)).tag(owner)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            note("Or drag its joint along the bar, down the side, or out toward the window’s corner.")
        }
    }

    // MARK: - Actions - Parts

    /// The column's header: what is picked, on a plate, its name, and where
    /// it stands.
    private func header(symbol: String, title: LocalizedStringResource, detail: Text) -> some View {
        HStack(spacing: CrestSpacing.medium) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .frame(width: Self.plate, height: Self.plate)
                .background {
                    RoundedRectangle(cornerRadius: CrestRadius.control, style: .continuous)
                        .fill(CrestColor.chromeSurface)
                }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title2.weight(.bold))
                detail
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
        }
    }

    private func section(
        _ title: LocalizedStringResource, readout: String? = nil, @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: CrestSpacing.small) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).crestCapsLabel()
                Spacer(minLength: CrestSpacing.small)
                if let readout {
                    Text(readout)
                        .fontWeight(.semibold)
                }
            }
            content()
        }
    }

    /// A switch with its name, and what it does under it.
    private func option(_ title: LocalizedStringResource, note: LocalizedStringResource, isOn: Binding<Bool>)
        -> some View
    {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .fontWeight(.semibold)
                Text(note)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .toggleStyle(.switch)
    }

    private func note(_ text: LocalizedStringResource) -> some View {
        note(Text(text))
    }

    private func note(_ text: Text) -> some View {
        text
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Actions - Reading

    private var spacing: Binding<BrowserSidebarSpacing> {
        Binding(get: { appearance.sidebarSpacing }, set: { appearance.sidebarSpacing = $0 })
    }

    /// The corner preset the radius reads as, or none while it is one of
    /// the person's own.
    private var corners: Binding<CornerRadiusPreset?> {
        Binding(
            get: {
                CornerRadiusPreset.all.first {
                    abs($0.radius - appearance.cornerRadius) <= CornerRadiusPreset.tolerance
                }
            },
            set: { preset in
                guard let preset else { return }
                appearance.cornerRadius = preset.radius
            })
    }

    private func units(of piece: LayoutPiece) -> Binding<Int> {
        Binding(get: { piece.units }, set: { session.resize(piece, units: $0, grows: false) })
    }

    private func autoHides(of region: LayoutRegion) -> Binding<Bool> {
        Binding(get: { region.autoHides }, set: { session.setAutoHides(region.edge, $0) })
    }

    /// Each side and bar `plan` opens, with what its row reads out.
    private func regions(of plan: BrowserLayoutPlan) -> [(edge: LayoutEdge, readout: String)] {
        let sides = [plan.primary, plan.secondary].compactMap { $0 }.map { ($0.region.edge, readout(of: $0, in: plan)) }
        let bars = [plan.top, plan.bottom].compactMap { $0 }.map { ($0.region.edge, readout(of: $0)) }
        return sides + bars
    }

    /// How wide a side stands, and how many columns that gives it, or that
    /// it is a rail.
    private func readout(of side: BrowserLayoutPlan.Side, in plan: BrowserLayoutPlan) -> String {
        guard !side.isRail else { return String(localized: "Rail") }
        let width =
            side.region.edge == plan.primary?.region.edge
            ? plan.primaryWidth(keeping: model.sidebarWidth) : plan.secondaryWidth
        let columns = BrowserLayoutGrid(width: width).count
        let readout = AttributedString(localized: "\(Int(width.rounded())) pt · ^[\(columns) column](inflect: true)")
        return String(readout.characters)
    }

    private func readout(of bar: BrowserLayoutPlan.Bar) -> String {
        String(AttributedString(localized: "^[\(bar.rows.count) row](inflect: true)").characters)
    }
}

/// A side or bar the layout opens, in the settings column, which a click
/// picks.
private struct BrowserLayoutEditorRegionRow: View {
    let edge: LayoutEdge
    let readout: String
    let height: CGFloat
    let pick: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: pick) {
            HStack(spacing: CrestSpacing.small) {
                Image(systemName: edge.symbol)
                    .frame(width: 20)
                Text(edge.title)
                    .fontWeight(.semibold)
                Spacer(minLength: CrestSpacing.small)
                Text(readout)
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .padding(.horizontal, CrestSpacing.medium)
            .frame(height: height)
            .contentShape(Rectangle())
            .crestInteractiveSurface(
                isSelected: false, isHovering: isHovering, cornerRadius: CrestRadius.control,
                showsRestingSurface: true)
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }
}
