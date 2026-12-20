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
    /// The most rows the size cells show; a larger piece takes more by its
    /// grabber.
    private static let mostRowCells = 6
    /// The shares of what a side has left two growing pieces take, as
    /// their weights, and how each reads: a quarter to three quarters.
    private static let shares = [(1, 3), (1, 2), (1, 1), (2, 1), (3, 1)]
    private static let shareTitles = ["¼", "⅓", "½", "⅔", "¾"]
    /// The most buttons a field holds, as the core allows.
    private static let mostHeldButtons = 6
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
        let placement = session.frames.placement(of: piece.id)
        let span = placement?.span
        header(
            symbol: piece.kind.symbol, title: piece.kind.title, detail: Text(place.holder),
            summary: Text(piece.kind.summary))
        // Pins may hold a size's floor up to the most it takes; the size
        // still shows, to say so.
        let sizes = { (span: LayoutSpan) in span.maximum > span.minimum || placement?.holdsPins == true }
        if piece.kind.controlUnits == nil, let placement, placement.form == .column {
            columnSize(of: placement, sizes: sizes)
        } else if piece.kind.controlUnits == nil, let span, sizes(span) {
            runSize(
                of: piece, span: span, isAcross: placement?.form.isAcross ?? true,
                stands: placement.map(Self.shownUnits(of:)) ?? Int(piece.units))
        }
        if piece.kind.controlUnits == nil, let span, span.grows {
            option(
                "Grow", note: "Takes a share of the room the other pieces leave.",
                isOn: Binding(
                    get: { piece.grows },
                    set: { session.resize(placement?.growing($0) ?? piece.sized(grows: $0)) }))
        }
        // In a two-row bar, a piece with a card that tall may take both
        // rows, beside the others at the bar's nearer end.
        if piece.kind.spansBarRows, let shown = session.shown,
            BrowserLayoutEdit.rowsOfBar(holding: piece.id, in: shown) == LayoutEdge.maximumBarRows
        {
            option(
                "Both Rows", note: "Stands beside the bar’s rows at its nearer end.",
                isOn: Binding(
                    get: { BrowserLayoutPlan.spansRows(piece) },
                    set: { session.setSpansRows(of: piece.id, $0) }))
        }
        if placement?.form == .column, BrowserLayoutPlan.growsDownSide(piece),
            let other = sharer(of: piece, among: place.among)
        {
            share(of: piece, with: other)
        }
        // The buttons a field holds at each end, before the field's own look.
        if piece.kind.holdsButtons, placement?.form.isRail != true {
            fieldButtons(of: piece)
        }
        switch BrowserLayoutRole(piece.kind.role) {
        case .pinnedTiles:
            // Pins down a side stand in rows, which the piece lays out; in a
            // line they take a cell each.
            if let placement, placement.form == .column {
                pinRows(of: placement)
            }
        case .widgetDeck:
            // Down a wide side the widgets show compact or as cards.
            if placement?.form == .column {
                widgetLook
            }
        case .spaceSwitcher:
            // The Space switcher shows its Spaces as icons or dots, fitted to
            // its well or at a size of the person's.
            spaceSwitcherLook
        case .addressField:
            // The field's own look, which every field of the device's wears.
            if placement?.form.isRail != true {
                addressLook
            }
        case .pinnedCells:
            // Extensions hold to the middle of their room, or to a side; down
            // a rail there is no side to hold to.
            if placement?.form.isRail != true {
                extensionAlignment
            }
        case .windowControls, .command, .tabList, .spaceSelector, .emptyRoom:
            EmptyView()
        }
        about(piece, at: placement)
        if !piece.kind.isRequired {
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

    /// How many pins the piece holds, and that a larger size holds more
    /// where one does.
    private func pinsHeldLine(_ held: Int, at placement: BrowserLayoutEditorFrames.Placement) -> Text {
        guard held < TabPlacement.pinnedCapacity, let span = placement.span,
            (placement.columns?.upperBound ?? 0) > placement.columnCount || span.maximum > Int(placement.piece.units)
        else {
            return Text("Holds ^[\(held) pin](inflect: true).", comment: "How many pinned tabs the piece has room for.")
        }
        return Text(
            "Holds ^[\(held) pin](inflect: true). Make it bigger to pin more.",
            comment: "How many pinned tabs the piece has room for, at a size it may grow past.")
    }

    /// How the pinned tabs fill their rows: how many a row holds, and
    /// whether a short last row stretches across. Fewer to a row, the
    /// piece takes the rows its pins need.
    @ViewBuilder
    private func pinRows(of placement: BrowserLayoutEditorFrames.Placement) -> some View {
        let pinLayout = Binding(
            get: { self.pinLayout.wrappedValue },
            set: { layout in
                self.pinLayout.wrappedValue = layout
                holdPins(in: placement)
            })
        section("Pins per Row", readout: String(localized: pinLayout.wrappedValue.title)) {
            Picker("Pins per Row", selection: pinLayout) {
                ForEach(PinLayout.all, id: \.self) { layout in
                    if layout.preferredColumns == 0 {
                        Text("Auto", comment: "Pins per row: as many as balances the rows.").tag(layout)
                    } else {
                        Text(layout.preferredColumns, format: .number).tag(layout)
                    }
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            // Seven choices fit the column at the small size.
            .controlSize(.small)
        }
        option(
            "Fill the Row", note: "A short last row stretches across the piece.",
            isOn: Binding(get: { appearance.pinsFillRow }, set: { appearance.pinsFillRow = $0 }))
    }

    /// How the widget deck shows its widgets: compact capsules or cards.
    private var widgetLook: some View {
        let look = Binding(
            get: { appearance.widgetLook },
            set: { look in withAnimation(CrestMotion.spaceSwipe) { appearance.widgetLook = look } })
        return section("Look") {
            Picker("Look", selection: look) {
                ForEach(WidgetLook.all, id: \.self) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    /// How the Space switcher shows its Spaces, and whether it fits them to
    /// its well or keeps the size the person sets, which then scrolls.
    @ViewBuilder private var spaceSwitcherLook: some View {
        let display = Binding(
            get: { appearance.spaceIcons },
            set: { display in withAnimation(CrestMotion.styleChange) { appearance.chosenSpaceIcons = display } })
        section("Look") {
            Picker("Look", selection: display) {
                ForEach(BrowserSpaceIconDisplay.all) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        if !appearance.spaceIcons.showsDots {
            let sizing = Binding(
                get: { appearance.spaceIconSizing },
                set: { sizing in withAnimation(CrestMotion.styleChange) { appearance.spaceIconSizing = sizing } })
            let fixed = !appearance.spaceIconSizing.fitsStrip
            section(
                "Spaces",
                readout: fixed ? appearance.spaceIconScale.formatted(.percent.precision(.fractionLength(0))) : nil
            ) {
                Picker("Spaces", selection: sizing) {
                    ForEach(BrowserSpaceIconSizing.all, id: \.self) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                if fixed {
                    Slider(
                        value: Binding(get: { appearance.spaceIconScale }, set: { appearance.spaceIconScale = $0 }),
                        in: BrowserSpaceIconSizing.scaleRange, step: BrowserSpaceIconSizing.scaleStep
                    ) {
                        Text("Space Size")
                    }
                    .labelsHidden()
                }
            }
        }
    }

    /// What the address field shows and how it looks: the settings that were
    /// Settings › Appearance's, on the piece they change.
    @ViewBuilder private var addressLook: some View {
        let address = appearance.address
        let display = Binding(
            get: { address.display },
            set: { display in withAnimation(CrestMotion.styleChange) { address.display = display } })
        section("Address") {
            Picker("Address", selection: display) {
                ForEach(BrowserAddressAppearance.Display.allCases, id: \.self) { choice in
                    Text((AddressDisplay.named(choice.rawValue) ?? .twoLines).title).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        section("Fill", readout: address.fill.formatted(.percent.precision(.fractionLength(0)))) {
            Slider(value: Binding(get: { address.fill }, set: { address.fill = $0 }), in: 0...1) {
                Text("Fill")
            }
            .labelsHidden()
        }
        section("Border", readout: address.border.formatted(.percent.precision(.fractionLength(0)))) {
            Slider(value: Binding(get: { address.border }, set: { address.border = $0 }), in: 0...1) {
                Text("Border")
            }
            .labelsHidden()
        }
        option(
            "Accent While Editing", note: "The ring around the field takes the Space’s colour as you type.",
            isOn: Binding(get: { address.usesAccentWhenEditing }, set: { address.usesAccentWhenEditing = $0 }))
        option(
            "Grow Into the Palette", note: "The field grows into the command palette, rather than it opening in place.",
            isOn: Binding(
                get: { address.animatesIntoCommandPalette }, set: { address.animatesIntoCommandPalette = $0 }))
        option(
            "Tint the Palette", note: "The palette’s selected row takes the Space’s colour.",
            isOn: Binding(
                get: { address.tintsPaletteWithSpaceAccent }, set: { address.tintsPaletteWithSpaceAccent = $0 }))
    }

    /// The buttons `field` holds at its start and at its end, each kept at
    /// the edge or shown on hover, and the buttons it may take.
    @ViewBuilder private func fieldButtons(of field: LayoutPiece) -> some View {
        let plan = session.shown.map { BrowserLayoutPlan(editing: $0) }
        let holds = plan?.heldButtons(of: field) ?? field.holds ?? []
        section("Buttons at Start") {
            heldButtons(holds, leading: true, in: field, plan: plan)
        }
        section("Buttons at End") {
            heldButtons(holds, leading: false, in: field, plan: plan)
        }
    }

    /// The buttons at one end of `field`, and a menu adding another there.
    private func heldButtons(
        _ holds: [LayoutHeldButton], leading: Bool, in field: LayoutPiece, plan: BrowserLayoutPlan?
    ) -> some View {
        let available = BrowserLayoutEditorTray.offered.filter { $0.fitsInField && plan?.places($0) != true }
        return VStack(alignment: .leading, spacing: CrestSpacing.small) {
            ForEach(holds.filter { $0.leads == leading }) { held in
                heldRow(held, holds: holds, in: field)
            }
            Menu {
                ForEach(available, id: \.tag) { kind in
                    Button(String(localized: kind.title), systemImage: kind.symbol) {
                        let added = LayoutHeldButton(id: UUID(), kind: kind, leads: leading, showsOnHover: false)
                        session.hold(holds + [added], in: field)
                    }
                }
                .crestMenuActionLabelStyle()
            } label: {
                Label("Add Button", systemImage: "plus")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .disabled(available.isEmpty || holds.count >= Self.mostHeldButtons)
        }
    }

    /// One button the field holds: what it is, whether it keeps its room or
    /// shows on hover, and a menu moving it to the field's other end or out.
    private func heldRow(_ held: LayoutHeldButton, holds: [LayoutHeldButton], in field: LayoutPiece) -> some View {
        func changed(leads: Bool? = nil, showsOnHover: Bool? = nil) -> [LayoutHeldButton] {
            let moved = LayoutHeldButton(
                id: held.id, kind: held.kind, leads: leads ?? held.leads,
                showsOnHover: showsOnHover ?? held.showsOnHover)
            // A button moved to the other end goes nearest the address.
            guard leads != nil else { return holds.map { $0.id == held.id ? moved : $0 } }
            return holds.filter { $0.id != held.id } + [moved]
        }
        return HStack(spacing: CrestSpacing.small) {
            Label {
                Text(held.kind.title)
            } icon: {
                Image(systemName: held.kind.symbol)
            }
            .fontWeight(.semibold)
            .lineLimit(1)
            Spacer(minLength: CrestSpacing.small)
            Picker(
                "Shows",
                selection: Binding(
                    get: { held.showsOnHover }, set: { session.hold(changed(showsOnHover: $0), in: field) })
            ) {
                Text("Always").tag(false)
                Text("On Hover").tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
            .fixedSize()
            Menu {
                Group {
                    Button(
                        held.leads ? "Move to End" : "Move to Start",
                        systemImage: held.leads ? "arrow.right.to.line" : "arrow.left.to.line"
                    ) {
                        session.hold(changed(leads: !held.leads), in: field)
                    }
                    Button("Remove from Field", systemImage: "minus.circle", role: .destructive) {
                        session.hold(holds.filter { $0.id != held.id }, in: field)
                    }
                }
                .crestMenuActionLabelStyle()
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(Text("More for \(Text(held.kind.title))"))
        }
    }

    /// Where pinned extensions stand in the room their piece keeps, and a
    /// part-full last row with them.
    private var extensionAlignment: some View {
        let alignment = Binding(
            get: { appearance.pinnedExtensionAlignment },
            set: { appearance.pinnedExtensionAlignment = $0 })
        return section("Alignment") {
            Picker("Alignment", selection: alignment) {
                ForEach(PinnedExtensionAlignment.all, id: \.self) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    /// Grows the pinned tabs' piece down a wide side to the rows the most
    /// pins any Space has need at the count a row now holds, as far as the
    /// side lets it.
    private func holdPins(in placement: BrowserLayoutEditorFrames.Placement) {
        let piece = placement.piece
        guard !piece.grows, let span = placement.span else { return }
        let perRow = BrowserLayoutEditorFrames.pinsPerRow(width: placement.frame.width)
        let least = min((session.frames.mostPins + perRow - 1) / perRow, span.maximum)
        guard Int(piece.units) < least else { return }
        session.resize(piece.sized(units: least, grows: false))
    }

    /// The size of a piece down a wide side: the columns it takes across
    /// it by the rows it takes down, as cells, where either may change.
    @ViewBuilder
    private func columnSize(
        of placement: BrowserLayoutEditorFrames.Placement, sizes: (LayoutSpan) -> Bool
    ) -> some View {
        let piece = placement.piece
        let rows = placement.span.flatMap { sizes($0) ? $0 : nil }
        if rows != nil || placement.columns != nil {
            let columns = placement.columns ?? placement.columnCount...placement.columnCount
            let down = rows.map { $0.minimum...min($0.maximum, Self.mostRowCells) } ?? 1...1
            section("Size", readout: sizeReadout(of: placement)) {
                BrowserLayoutEditorSizeCells(
                    across: columns, down: down,
                    size: (
                        placement.columnCount,
                        piece.grows ? down.upperBound : min(Self.shownUnits(of: placement), down.upperBound)
                    )
                ) { across, down in
                    let reachesEnd = placement.firstColumn + across >= (placement.grid?.count ?? across)
                    session.resize(
                        piece.sized(
                            units: rows == nil ? nil : down, grows: rows == nil ? nil : false,
                            breadth: placement.columns == nil ? nil : reachesEnd ? 0 : across))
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
                        : rangeLine(columns: nil, rows: span)))
        }
    }

    /// How much of what a side has left `piece` takes beside `other`, the
    /// one other piece that grows there.
    private func share(of piece: LayoutPiece, with other: LayoutPiece) -> some View {
        section("Share") {
            Picker(
                "Share",
                selection: Binding(
                    get: { Self.shares.firstIndex { $0 == (piece.weight, other.weight) } ?? 2 },
                    set: { session.share(piece, with: other, weights: Self.shares[$0]) })
            ) {
                ForEach(Self.shareTitles.indices, id: \.self) { index in
                    Text(verbatim: Self.shareTitles[index]).tag(index)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            note(Text("Of the room left beside \(Text(other.kind.title))."))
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
        if plan.primary?.region.edge != edge {
            hidesWithSidebar(side.region, in: plan)
        }
    }

    @ViewBuilder
    private func bar(_ bar: BrowserLayoutPlan.Bar, plan: BrowserLayoutPlan) -> some View {
        let edge = bar.region.edge
        let holdsWindowButtons = BrowserLayoutPlan.startsWithWindowButtons(bar.region.items)
        header(symbol: edge.symbol, title: edge.title, detail: Text(verbatim: readout(of: bar)))
        if let shown = session.shown {
            let least = BrowserLayoutEdit.leastRows(of: edge, in: shown)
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
        }
        option(
            "Hide Until Pointed At",
            note: holdsWindowButtons
                ? "Not while it holds the window’s buttons." : "Slides in over the page from the window’s edge.",
            isOn: autoHides(of: bar.region)
        )
        .disabled(holdsWindowButtons)
        hidesWithSidebar(bar.region, in: plan)
    }

    /// The switch that takes `region` away with the sidebar, which a layout
    /// without one has no use for.
    private func hidesWithSidebar(_ region: LayoutRegion, in plan: BrowserLayoutPlan) -> some View {
        option(
            "Hide with Sidebar",
            note: plan.primary == nil
                ? "This layout has no sidebar." : "Goes when the Sidebar Button or ⌘S hides the sidebar.",
            isOn: Binding(get: { region.hidesWithSidebar }, set: { session.setHidesWithSidebar(region.edge, $0) })
        )
        .disabled(plan.primary == nil)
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
                Text(title)
                    .font(.title2.weight(.bold))
                detail
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
        }
    }

    /// Back to the layout's own settings, letting go of what is picked.
    private var back: some View {
        Button {
            session.selected = nil
        } label: {
            Label("This Layout", systemImage: "chevron.left")
                .labelStyle(.iconOnly)
                .font(.system(size: 15, weight: .semibold))
        }
        .buttonStyle(CrestChromeButtonStyle())
        .help("This Layout")
        .padding(.leading, -CrestSpacing.small)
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

    private var pinLayout: Binding<PinLayout> {
        Binding(
            get: { PinLayout.all.first { $0.preferredColumns == appearance.pinColumns } ?? .balanced },
            set: { appearance.pinColumns = $0.preferredColumns })
    }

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
    /// otherwise.
    private static func shownUnits(of placement: BrowserLayoutEditorFrames.Placement) -> Int {
        placement.holdsPins ? placement.standingUnits : Int(placement.piece.units)
    }

    /// The sizes a piece takes down a wide side, each way it may change.
    private func rangeLine(columns: ClosedRange<Int>?, rows: LayoutSpan?) -> String {
        // A size the pins hold at its most reads as that one size.
        let across = columns.map {
            $0.lowerBound == $0.upperBound
                ? String(AttributedString(localized: "^[\($0.lowerBound) column](inflect: true)").characters)
                : String(localized: "\($0.lowerBound)–\($0.upperBound) columns")
        }
        let down = rows.map {
            $0.minimum == $0.maximum
                ? String(AttributedString(localized: "^[\($0.minimum) row](inflect: true)").characters)
                : String(localized: "\($0.minimum)–\($0.maximum) rows")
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
