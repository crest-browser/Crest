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
    /// The most lines a title takes, and how far it narrows to fit them.
    private static let mostTitleLines = 3
    private static let leastTitleScale: CGFloat = 0.8
    /// The room between the column's sections.
    private static let sectionSpacing: CGFloat = 20
    /// The room a fact's symbol keeps, so what each says lines up.
    private static let factSymbolWidth: CGFloat = 18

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
        let plan = BrowserLayoutPlan(editing: shown).measured(by: model.browser.core)
        switch session.selected {
        case .piece(let id):
            if let place = BrowserLayoutEdit.place(of: id, in: shown) {
                piece(place, described: session.description(of: id))
            } else {
                layout(shown, plan: plan)
            }
        case .region(let edge):
            if let side = plan.side(along: edge) {
                self.side(side, plan: plan)
            } else if let bar = plan.bar(along: edge) {
                self.bar(bar, plan: plan)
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
                detail: shown.isCustomized ? Text("Arranged by you") : Text("The default layout"), goesBack: false)
            section("Spacing") {
                Picker("Spacing", selection: spacing) {
                    ForEach(SidebarSpacing.all, id: \.self) { spacing in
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
    private func piece(_ place: BrowserLayoutEdit.Place, described: LayoutPieceDescription?) -> some View {
        let piece = place.piece
        header(
            // A group's first icon beside its name would pass for that button
            // alone, and for Back where that is the first.
            symbol: piece.isGroup ? piece.kind.symbol : piece.part.symbol, title: piece.title,
            detail: Text(place.holder),
            summary: piece.summary.map { Text($0) })
        ForEach(described?.rows ?? [], id: \.setting) { row in
            BrowserLayoutPieceSetting(row: row, piece: piece, session: session)
        }
        about(piece, held: described?.pinsHeld)
        if !piece.kind.isRequired {
            Button(role: .destructive) {
                session.remove(piece)
                session.selected = nil
            } label: {
                Label(piece.isGroup ? "Remove Group" : "Remove from Layout", systemImage: "minus.circle")
            }
            .buttonStyle(.crestDestructive(tint: CrestColor.danger))
            .fixedSize()
        }
    }

    /// What is true of the piece: how many pins it holds where it stands,
    /// then what the core says of its kind wherever it stands. A piece with
    /// nothing to add shows no list.
    @ViewBuilder
    private func about(_ piece: LayoutPiece, held: LayoutPinsHeld?) -> some View {
        let traits = piece.kind.traits
        if held != nil || !traits.isEmpty {
            section("About") {
                VStack(alignment: .leading, spacing: CrestSpacing.small) {
                    if let held { fact(symbol: piece.kind.symbol, pinsHeldLine(held)) }
                    ForEach(traits, id: \.tag) { trait in
                        fact(symbol: trait.symbol, Text(trait.title))
                    }
                }
            }
        }
    }

    private func pinsHeldLine(_ held: LayoutPinsHeld) -> Text {
        guard held.holdsMoreLarger else {
            return Text(
                "Holds ^[\(held.count) pin](inflect: true).", comment: "How many pinned tabs the piece has room for.")
        }
        return Text(
            "Holds ^[\(held.count) pin](inflect: true). Make it bigger to pin more.",
            comment: "How many pinned tabs the piece has room for, at a size it may grow past.")
    }

    // MARK: - Actions - A Side, a Bar or a Corner

    @ViewBuilder
    private func side(_ side: BrowserLayoutPlan.Side, plan: BrowserLayoutPlan) -> some View {
        let edge = side.region.edge
        header(symbol: edge.seen.symbol, title: edge.seen.title, detail: Text(verbatim: readout(of: side, in: plan)))
        section("Width") {
            Stepper {
                Text(readout(of: side, in: plan))
                    .font(CrestTypography.label)
                    .monospacedDigit()
            } onIncrement: {
                session.stepEdge(edge, from: width(of: side, in: plan), back: false)
            } onDecrement: {
                session.stepEdge(edge, from: width(of: side, in: plan), back: true)
            }
            note("Or drag its handle. Its columns follow the width; narrow enough, it becomes a rail.")
        }
        section("Edge") {
            Picker("Edge", selection: Binding(get: { edge }, set: { if $0 != edge { session.mirror() } })) {
                ForEach(LayoutEdge.all.filter(\.isSide), id: \.self) { edge in
                    Text(edge.seen.title).tag(edge)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        option(
            "Hide Until Pointed At", note: "Slides in over the page from the window’s edge.",
            isOn: autoHides(of: side.region))
        if plan.primary?.region.edge != edge {
            hidesWithSidebar(side.region, in: plan)
        }
    }

    @ViewBuilder
    private func bar(_ bar: BrowserLayoutPlan.Bar, plan: BrowserLayoutPlan) -> some View {
        let edge = bar.region.edge
        let staysShown = plan.keptShown.contains(edge)
        header(symbol: edge.seen.symbol, title: edge.seen.title, detail: Text(verbatim: readout(of: bar)))
        // A bar keeps a row for each that holds pieces.
        let least = bar.rows.filter(BrowserLayoutPlan.holdsPieces).count
        section("Rows") {
            Picker(
                "Rows",
                selection: Binding(get: { bar.rows.count }, set: { session.setRows(of: edge, $0) })
            ) {
                ForEach(1...LayoutEdge.maximumBarRows, id: \.self) { rows in
                    Text(verbatim: rows.formatted()).tag(rows)
                        .selectionDisabled(rows < least)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            note(
                bar.rows.count < LayoutEdge.maximumBarRows
                    ? "Pieces past its end wrap onto a second row while the window is narrow."
                    : "Pieces past its end fold into More.")
        }
        option(
            "Hide Until Pointed At",
            note: staysShown
                ? "Not while a corner beside it holds its own pieces."
                : "Slides in over the page from the window’s edge.",
            isOn: autoHides(of: bar.region)
        )
        .disabled(staysShown)
        hidesWithSidebar(bar.region, in: plan)
    }

    /// The switch that takes `region` away with the sidebar, which a layout
    /// without one has no use for.
    private func hidesWithSidebar(_ region: LayoutRegion, in plan: BrowserLayoutPlan) -> some View {
        let staysShown = plan.keptShown.contains(region.edge)
        let note: LocalizedStringResource =
            if plan.primary == nil {
                "This layout has no sidebar."
            } else if staysShown {
                "Not while a corner beside it holds its own pieces."
            } else {
                "Goes when the Sidebar Button hides the sidebar."
            }
        return option(
            "Hide with Sidebar", note: note,
            isOn: Binding(get: { region.hidesWithSidebar }, set: { session.setHidesWithSidebar(region.edge, $0) })
        )
        .disabled(plan.primary == nil || staysShown)
    }

    @ViewBuilder
    private func corner(_ corner: LayoutCorner, owner: LayoutCornerOwner) -> some View {
        header(
            symbol: corner.seen.symbol, title: corner.seen.title,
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
    /// it stands, and under them what it is. Anything picked has the way
    /// back to the layout's own settings before it, as a settings page has.
    private func header(
        symbol: String, title: LocalizedStringResource, detail: Text, summary: Text? = nil, goesBack: Bool = true
    ) -> some View {
        VStack(alignment: .leading, spacing: CrestSpacing.medium) {
            headline(symbol: symbol, title: title, detail: detail, goesBack: goesBack)
            if let summary {
                note(summary)
            }
        }
    }

    private func headline(symbol: String, title: LocalizedStringResource, detail: Text, goesBack: Bool) -> some View {
        HStack(spacing: CrestSpacing.medium) {
            if goesBack {
                back
            }
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .frame(width: Self.plate, height: Self.plate)
                .background {
                    RoundedRectangle(cornerRadius: CrestRadius.control, style: .continuous)
                        .fill(CrestColor.chromeSurface)
                }
            VStack(alignment: .leading, spacing: 2) {
                // A group's name lists its buttons, which one line can't hold.
                Text(title)
                    .font(.title2.weight(.bold))
                    .lineLimit(Self.mostTitleLines)
                    .minimumScaleFactor(Self.leastTitleScale)
                    .fixedSize(horizontal: false, vertical: true)
                detail
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    /// Back to the layout's own settings, letting go of what is picked.
    private var back: some View {
        Button {
            session.selected = nil
        } label: {
            Label("This Layout", systemImage: "chevron.backward")
                .labelStyle(.iconOnly)
                .font(.system(size: 15, weight: .semibold))
        }
        .buttonStyle(CrestChromeButtonStyle())
        .help("This Layout")
        .padding(.leading, -CrestSpacing.small)
    }

    /// A titled part of the column.
    private func section(
        _ title: LocalizedStringResource, readout: String? = nil, @ViewBuilder content: () -> some View
    ) -> some View {
        BrowserLayoutSettingsSection(title: title, readout: readout, content: content)
    }

    /// A switch with its name, and what it does under it.
    private func option(_ title: LocalizedStringResource, note: LocalizedStringResource, isOn: Binding<Bool>)
        -> some View
    {
        BrowserLayoutSettingsOption(title: title, note: note, isOn: isOn)
    }

    /// One thing true of a piece: its symbol, then what it says.
    private func fact(symbol: String, _ text: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CrestSpacing.small) {
            Image(systemName: symbol)
                .frame(width: Self.factSymbolWidth)
            text
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.secondary)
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

    private var spacing: Binding<SidebarSpacing> {
        appearance.binding(appearance.sidebarSpacing) { ChooseSidebarSpacing(spacing: $0) }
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
                appearance.send(ChooseCornerRadius(preset: preset))
            })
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
        let width = width(of: side, in: plan)
        let columns = BrowserLayoutGrid(width: width).count
        let readout = AttributedString(localized: "\(Int(width.rounded())) pt · ^[\(columns) column](inflect: true)")
        return String(readout.characters)
    }

    /// How wide `side` stands in the window.
    private func width(of side: BrowserLayoutPlan.Side, in plan: BrowserLayoutPlan) -> CGFloat {
        side.region.edge == plan.primary?.region.edge
            ? plan.primaryWidth(keeping: model.sidebarWidth) : plan.secondaryWidth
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
                Image(systemName: edge.seen.symbol)
                    .frame(width: 20)
                Text(edge.seen.title)
                    .fontWeight(.semibold)
                Spacer(minLength: CrestSpacing.small)
                Text(readout)
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.forward")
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
