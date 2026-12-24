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
    /// The most rows the size cells show; a larger piece takes more by its
    /// grabber.
    private static let mostRowCells = 6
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
                piece(place, plan: plan)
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
    private func piece(_ place: BrowserLayoutEdit.Place, plan: BrowserLayoutPlan) -> some View {
        let piece = place.piece
        let placement = session.frames.placement(of: piece.id)
        let span = placement?.span
        header(
            // A group's first icon beside its name would pass for that button
            // alone, and for Back where that is the first.
            symbol: piece.isGroup ? piece.kind.symbol : piece.part.symbol, title: piece.title,
            detail: Text(place.holder),
            summary: piece.summary.map { Text($0) })
        // Pins may hold a size's floor up to the most it takes; the size
        // still shows, to say so.
        let sizes = { (span: LayoutSpan) in span.maximum > span.minimum || placement?.holdsPins == true }
        if let placement, placement.form == .column {
            columnSize(of: placement, sizes: sizes)
        } else if let span, sizes(span) {
            runSize(
                of: piece, span: span, isAcross: placement?.form.isAcross ?? true,
                stands: placement.map(Self.shownUnits(of:)) ?? Int(piece.units))
        }
        if let span, span.grows {
            option(
                "Grow", note: "Takes a share of the room the other pieces leave.",
                isOn: Binding(
                    get: { piece.grows },
                    set: { session.resize(placement?.growing($0) ?? piece.sized(grows: $0)) }))
        }
        // In a two-row bar, a piece with a card that tall, or a group, may
        // take both rows, beside the others at the bar's nearer end.
        if plan.maySpanRows.contains(piece.id), let shown = session.shown,
            BrowserLayoutEdit.rowsOfBar(holding: piece.id, in: shown) == LayoutEdge.maximumBarRows
        {
            option(
                "Both Rows",
                note: BrowserLayoutEdit.holdsWindowButtons(inBarHolding: piece.id, in: shown)
                    ? "Stands beside the bar’s rows, at the end across from the window’s buttons."
                    : "Stands beside the bar’s rows at its nearer end.",
                isOn: Binding(
                    get: { BrowserLayoutPlan.spansRows(piece) },
                    set: { session.setSpansRows(of: piece.id, $0) }))
        }
        if placement?.form == .column, BrowserLayoutPlan.growsDownSide(piece),
            let other = sharer(of: piece, among: place.among)
        {
            share(of: piece, with: other)
        }
        // What the component itself offers: its buttons and look, how its
        // pins fill their rows, and the like.
        BrowserLayoutComponentRegistry(
            piece.kind,
            .settings(BrowserLayoutPieceSettings(piece: piece, placement: placement, plan: plan, session: session)))
        about(piece, at: placement)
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
    private func about(_ piece: LayoutPiece, at placement: BrowserLayoutEditorFrames.Placement?) -> some View {
        // A piece that grows holds every pin, so it names no count.
        let held = piece.grows ? nil : placement?.pinsHeld
        let traits = piece.kind.traits
        if held != nil || !traits.isEmpty {
            section("About") {
                VStack(alignment: .leading, spacing: CrestSpacing.small) {
                    if let held, let placement {
                        fact(symbol: piece.kind.symbol, pinsHeldLine(held, at: placement))
                    }
                    ForEach(traits, id: \.tag) { trait in
                        fact(symbol: trait.symbol, Text(trait.title))
                    }
                }
            }
        }
    }

    /// How many pins the piece holds, and that a larger size than it stands
    /// at holds more where one does.
    private func pinsHeldLine(_ held: Int, at placement: BrowserLayoutEditorFrames.Placement) -> Text {
        guard held < TabPlacement.pinnedCapacity, let span = placement.span,
            (placement.columns?.upperBound ?? 0) > placement.columnCount
                || span.maximum > Self.shownUnits(of: placement)
        else {
            return Text("Holds ^[\(held) pin](inflect: true).", comment: "How many pinned tabs the piece has room for.")
        }
        return Text(
            "Holds ^[\(held) pin](inflect: true). Make it bigger to pin more.",
            comment: "How many pinned tabs the piece has room for, at a size it may grow past.")
    }

    /// The size of a piece down a wide side: the columns it takes across
    /// it by the rows it takes down, as cells, where either may change.
    @ViewBuilder
    private func columnSize(
        of placement: BrowserLayoutEditorFrames.Placement, sizes: (LayoutSpan) -> Bool
    ) -> some View {
        let piece = placement.piece
        let stands = Self.shownUnits(of: placement)
        let rows = placement.span.flatMap { sizes($0) ? Self.rows($0, standing: stands) : nil }
        if rows != nil || placement.columns != nil {
            let columns = placement.columns ?? placement.columnCount...placement.columnCount
            let down = rows.map { $0.lowerBound...min($0.upperBound, Self.mostRowCells) } ?? 1...1
            section("Size", readout: sizeReadout(of: placement)) {
                BrowserLayoutEditorSizeCells(
                    across: columns, down: down,
                    size: (
                        placement.columnCount,
                        piece.grows ? down.upperBound : min(stands, down.upperBound)
                    )
                ) { across, down in
                    // One that reaches the side's far end takes what it is
                    // left, as the core keeps it.
                    session.resize(
                        piece.sized(
                            units: rows == nil ? nil : down, grows: rows == nil ? nil : false,
                            breadth: placement.columns == nil ? nil : across))
                }
                note(Text(rangeLine(columns: placement.columns, rows: rows)))
            }
        }
    }

    /// The size of a piece along a bar's row or down a rail, as a line of
    /// cells that narrow to fit however far it may reach.
    /// `stands` is the units it stands at, which pins past its size raise.
    private func runSize(of piece: LayoutPiece, span: LayoutSpan, isAcross: Bool, stands: Int) -> some View {
        let readout =
            piece.grows
            ? String(localized: "Grows")
            : isAcross
                ? String(AttributedString(localized: "^[\(stands) column](inflect: true)").characters)
                : String(AttributedString(localized: "^[\(stands) row](inflect: true)").characters)
        return section("Size", readout: readout) {
            BrowserLayoutEditorSizeCells(
                across: span.minimum...span.maximum, down: 1...1,
                size: (piece.grows ? span.maximum : min(stands, span.maximum), 1)
            ) { units, _ in
                session.resize(piece.sized(units: units, grows: false))
            }
            note(
                Text(
                    isAcross
                        ? rangeLine(columns: span.minimum...span.maximum, rows: nil)
                        : rangeLine(columns: nil, rows: Self.rows(span, standing: stands))))
        }
    }

    /// How much of what a side has left `piece` takes beside `other`, the
    /// one other piece that grows there.
    private func share(of piece: LayoutPiece, with other: LayoutPiece) -> some View {
        section("Share") {
            Picker(
                "Share",
                selection: Binding(
                    get: { LayoutShare.of(piece.weight, otherWeight: other.weight) },
                    set: { session.share(piece, with: other, share: $0) })
            ) {
                ForEach(LayoutShare.all, id: \.tag) { share in
                    Text(verbatim: share.title).tag(share)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            note(Text("Of the room left beside \(Text(other.part.title))."))
        }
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

    /// The one other piece that grows down the side with `piece`, which it
    /// shares what the side has left with: on a line of its own, since
    /// pieces side by side grow as one.
    private func sharer(of piece: LayoutPiece, among pieces: [LayoutPiece]) -> LayoutPiece? {
        let line = session.frames.placement(of: piece.id)?.frame.minY
        let others = pieces.filter {
            $0.id != piece.id && BrowserLayoutPlan.growsDownSide($0)
                && session.frames.placement(of: $0.id)?.frame.minY != line
        }
        return others.count == 1 ? others[0] : nil
    }

    /// What a piece down a wide side takes: its columns, and its rows or
    /// that it grows.
    private func sizeReadout(of placement: BrowserLayoutEditorFrames.Placement) -> String {
        let piece = placement.piece
        let columns = placement.columnCount
        guard placement.span.map({ $0.maximum > $0.minimum || placement.holdsPins }) == true else {
            return String(AttributedString(localized: "^[\(columns) column](inflect: true)").characters)
        }
        if piece.grows {
            return String(AttributedString(localized: "^[\(columns) column](inflect: true), grows").characters)
        }
        return String(localized: "\(columns) × \(Self.shownUnits(of: placement))")
    }

    /// The units the settings name for a placed piece: the size it stands
    /// at where it holds pins, which pins past its size raise, and its size
    /// otherwise, a group's its columns.
    private static func shownUnits(of placement: BrowserLayoutEditorFrames.Placement) -> Int {
        if let columns = placement.piece.controlColumns { return columns }
        return placement.holdsPins ? placement.standingUnits : Int(placement.piece.units)
    }

    /// The rows a piece that stands `stands` tall may take: those of `span`,
    /// and the size it stands at, which another Space's pins may ask more
    /// than.
    private static func rows(_ span: LayoutSpan, standing stands: Int) -> ClosedRange<Int> {
        min(span.minimum, max(1, stands))...span.maximum
    }

    /// The sizes a piece takes down a wide side, each way it may change.
    private func rangeLine(columns: ClosedRange<Int>?, rows: ClosedRange<Int>?) -> String {
        // A size the pins hold at its most reads as that one size.
        let across = columns.map {
            $0.lowerBound == $0.upperBound
                ? String(AttributedString(localized: "^[\($0.lowerBound) column](inflect: true)").characters)
                : String(localized: "\($0.lowerBound)–\($0.upperBound) columns")
        }
        let down = rows.map {
            $0.lowerBound == $0.upperBound
                ? String(AttributedString(localized: "^[\($0.lowerBound) row](inflect: true)").characters)
                : String(localized: "\($0.lowerBound)–\($0.upperBound) rows")
        }
        return [across, down].compactMap { $0 }.joined(separator: " · ")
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
