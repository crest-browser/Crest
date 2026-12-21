import SwiftUI

/// The shown Space's open tabs across a bar, or down a rail as icons: a chip
/// for each tab, for each folder, which opens to its tabs, and for each
/// split, which shows its tabs side by side. Across a bar the tabs share its
/// room as `BrowserLayoutStripFit` says, a folder opens in the row on its
/// band, and the strip scrolls once its chips reach their narrowest; after a
/// Close the chips keep their widths while the pointer stays on the strip.
struct BrowserLayoutTabStrip: View {
    // MARK: - Types

    /// The rows the strip shows, in the order it shows them, for a chip
    /// lifted off it.
    private struct Lifting {
        let saved: [SidebarRow]
        let current: [SidebarRow]
        let space: SpaceModel
        /// What the strip shows across a bar, each open folder with what
        /// its band holds, by the entry's id; empty down a rail.
        let shown: [UUID: BrowserLayoutStripFit.Entry]

        /// Each row the strip shows, by its id, those in its bands among them.
        var rows: [UUID: SidebarRow] {
            var rows: [UUID: SidebarRow] = [:]
            func add(_ entry: BrowserLayoutStripFit.Entry) {
                rows[entry.id] = entry.row
                entry.items.forEach(add)
            }
            for row in saved + current {
                rows[row.id] = row
                shown[row.id].map(add)
            }
            return rows
        }

        /// The strip's entries in order, with the line between the lists
        /// where it shows one.
        var entries: [UUID] {
            let divider = !saved.isEmpty && !current.isEmpty ? [BrowserLayoutStripLift.divider] : []
            return saved.map(\.id) + divider + current.map(\.id)
        }

        /// The strip's entries in order, each open folder as its band, for
        /// a tab or a split carried into bands and out of them.
        var items: [BrowserLayoutStripLift.Item] {
            func item(_ entry: BrowserLayoutStripFit.Entry) -> BrowserLayoutStripLift.Item {
                guard entry.row.kind == .folder, entry.isOpen else { return .chip(entry.id) }
                return BrowserLayoutStripLift.Item(id: entry.id, band: entry.items.map(item))
            }
            return entries.map { id in shown[id].map(item) ?? .chip(id) }
        }

        /// The deepest chip of `rowID`'s entry the strip draws at `x`: a
        /// chip in an open folder's band, or the entry's own.
        func chip(of rowID: UUID, at x: CGFloat, spans: [UUID: BrowserLayoutStripLift.Span]) -> UUID? {
            func pressed(_ entry: BrowserLayoutStripFit.Entry) -> UUID? {
                for item in entry.items {
                    if let id = pressed(item) { return id }
                }
                guard let span = spans[entry.id], x >= span.start, x <= span.end else { return nil }
                return entry.id
            }
            return shown[rowID].flatMap(pressed)
        }

        /// The list each row stands in.
        var placements: [UUID: TabPlacement] {
            var placements: [UUID: TabPlacement] = [:]
            for row in saved { placements[row.id] = .saved }
            for row in current { placements[row.id] = .current }
            return placements
        }
    }

    /// An entry or a chip of the strip measured along it and shifted by
    /// `shift`: at once while it is carried, and with the strip's motion
    /// otherwise. A raised one draws over what it passes; one that shows
    /// the parts of the chip held over draws over its neighbours, and under
    /// the carried chip.
    struct Placed: ViewModifier {
        let shift: CGFloat
        let isAcross: Bool
        let isRaised: Bool
        var showsParts = false
        let measured: (BrowserLayoutStripLift.Span) -> Void

        func body(content: Content) -> some View {
            content
                .onGeometryChange(for: BrowserLayoutStripLift.Span.self) { proxy in
                    let frame = proxy.frame(in: BrowserLayoutTabStrip.coordinates)
                    return isAcross
                        ? .init(start: frame.minX, length: frame.width)
                        : .init(start: frame.minY, length: frame.height)
                } action: {
                    measured($0)
                }
                .offset(x: isAcross ? shift : 0, y: isAcross ? 0 : shift)
                .zIndex(isRaised ? 2 : showsParts ? 1 : 0)
        }
    }

    // MARK: - Static Variables

    /// How far the strip holds its entries in from its ends.
    private static let endInset: CGFloat = 2
    /// How far the line between saved and current tabs reaches along a
    /// row: the line and the room either side of it.
    private static let dividerReach: CGFloat = 1 + 2 * endInset
    /// The strip's own coordinates, which a carried chip is measured in.
    static let coordinates = NamedCoordinateSpace.named("BrowserLayoutTabStrip")

    // MARK: - Variables

    let model: BrowserRootModel
    let form: BrowserLayoutPieceForm
    /// Whether each Space a swipe has in view pages through the strip, as
    /// it does outside the editor.
    var pages = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The chip the pointer carries along the strip, if any.
    @State private var lift: BrowserLayoutStripLift?
    /// How far the chip landing in its place still stands from it.
    @State private var landing: BrowserLayoutStripLift.Motion?
    /// Where each entry of the strip stands along it.
    @State private var spans: [UUID: BrowserLayoutStripLift.Span] = [:]
    /// Where each chip of the strip stands along it, those in a band and a
    /// band's own chip among them.
    @State private var chipSpans: [UUID: BrowserLayoutStripLift.Span] = [:]
    /// The fit the chips keep after a Close, until the pointer leaves the
    /// strip, so the next Close lands under it.
    @State private var heldFit: BrowserLayoutStripFit?
    /// The tab chip the pointer is over, which wears a plate.
    @State private var hoveredID: UUID?
    /// The chip a carried chip is held still over, with its parts open.
    @State private var hold: BrowserLayoutStripHold?
    /// Where the pointer last came to rest while carrying, and the wait for
    /// the chip under it to open its parts.
    @State private var restingAt: CGFloat?
    @State private var holdWait: Task<Void, Never>?

    private var isRail: Bool { form.isRail }

    /// The room the strip leaves between its entries.
    private var spacing: CGFloat { form.isAcross || isRail ? BrowserLayoutPlan.gutter : 2 }

    // MARK: - Actions - Presentation

    var body: some View {
        let shownID = model.browser.shownSpace?.id
        // Each Space a swipe has in view, in the order they stand, slides
        // through the piece; the editor shows the shown Space's alone.
        let sample = pages ? model.layoutSwipe.sample : nil
        let spaceIDs = pages ? model.layoutSwipe.spaceIDs(shownID: shownID) : shownID.map { [$0] } ?? []
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                ForEach(spaceIDs, id: \.self) { spaceID in
                    if let space = model.browser.spaceModel(spaceID) {
                        strip(of: space, in: proxy.size)
                            // Each page wears its own Space's ink, so the one
                            // a swipe leaves keeps it as it goes.
                            .modifier(SpaceColorScheme(branding: space.settings.look))
                            // The shown Space's chips take the window's
                            // selection, which glides to and from them.
                            .environment(
                                \.browserLayoutSelection, takesSelection(spaceID) ? model.layoutSelection : nil
                            )
                            .environment(
                                \.browserSidebarSelectionGlide,
                                takesSelection(spaceID) ? model.layoutSelection.glide : nil
                            )
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .modifier(
                                BrowserLayoutSpacePage(
                                    sample: sample, spaceID: spaceID, step: proxy.size.width + BrowserLayoutPlan.gutter)
                            )
                            .allowsHitTesting(spaceID == shownID)
                            .accessibilityHidden(spaceID != shownID)
                    }
                }
            }
            // A settling slide moves the pages on its own curve, wherever
            // the piece stands.
            .animation(pages ? model.layoutSwipe.settleAnimation : nil, value: sample)
        }
        .modifier(BrowserLayoutSpacePageEnds(travel: model.layoutSwipe.travel, softens: sample != nil && !reduceMotion))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Open tabs")
    }

    /// `space`'s tabs in a strip `size` big, which scrolls past their
    /// narrowest, fading at an end it runs past and bringing the shown
    /// tab's chip into view, with New Tab after it.
    private func strip(of space: SpaceModel, in size: CGSize) -> some View {
        let saved = space.sidebar.section(.saved).rows
        let current = space.sidebar.section(.current).rows
        let shownRowID = (saved + current).first { BrowserLayoutTabChip.shows($0, in: space, of: model) }?.id
        let line = form.isAcross ? AnyLayout(HStackLayout(spacing: spacing)) : AnyLayout(VStackLayout(spacing: spacing))
        let entries = form.isAcross ? (saved + current).map { entry(for: $0, in: space) } : []
        let fit =
            heldFit
            ?? BrowserLayoutStripFit.solve(
                entries, room: room(in: size.width, divided: !saved.isEmpty && !current.isEmpty))
        return line {
            if form.isAcross, saved.isEmpty, current.isEmpty {
                // An empty Space's strip offers a tab at its start, named, as
                // the sidebar's New Tab row does.
                namedNewTabButton
                    .padding(.horizontal, Self.endInset)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                tabs(of: space, saved: saved, current: current, entries: entries, fit: fit, shownRowID: shownRowID)
            }
        }
    }

    /// The strip's chips, which scroll past their narrowest, then New Tab.
    @ViewBuilder private func tabs(
        of space: SpaceModel, saved: [SidebarRow], current: [SidebarRow], entries: [BrowserLayoutStripFit.Entry],
        fit: BrowserLayoutStripFit, shownRowID: UUID?
    ) -> some View {
        ScrollViewReader { reader in
            ScrollView(form.isAcross ? .horizontal : .vertical, showsIndicators: false) {
                stack(
                    saved: saved, current: current, space: space,
                    entries: Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) }), fit: fit
                )
                // The window's selection on its way, under the chips.
                .background { BrowserLayoutSelectionSlice() }
                .coordinateSpace(Self.coordinates)
                .padding(form.isAcross ? .horizontal : .vertical, Self.endInset)
                .padding(.horizontal, form.isAcross || isRail ? 0 : BrowserSidebarMetrics.layerInset)
                .modifier(BrowserLayoutSidewaysWheel())
                .modifier(BrowserLayoutSelectionRoom())
            }
            .modifier(BrowserLayoutPlainScrollEdges())
            .modifier(BrowserLayoutStripEnds(isAcross: form.isAcross))
            .onHover { isOver in
                // The chips keep their widths after a Close until the
                // pointer leaves the strip.
                guard !isOver, heldFit != nil else { return }
                withAnimation(.spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion)) {
                    heldFit = nil
                }
            }
            .onAppear { if let shownRowID { reader.scrollTo(shownRowID) } }
            .onChange(of: shownRowID) { _, shownRowID in
                guard let shownRowID else { return }
                withAnimation(CrestMotion.scrollAlignment.unlessReducingMotion(reduceMotion)) {
                    reader.scrollTo(shownRowID)
                }
            }
        }
        newTabButton
            .padding(form.isAcross ? .trailing : .bottom, Self.endInset)
            .frame(maxWidth: form.isAcross ? nil : .infinity, alignment: isRail ? .center : .leading)
            .padding(.horizontal, form.isAcross || isRail ? 0 : BrowserSidebarMetrics.layerInset)
    }

    /// The saved tabs and folders, then the current tabs, as the sidebar
    /// lists them, with a line between the two.
    @ViewBuilder private func stack(
        saved: [SidebarRow], current: [SidebarRow], space: SpaceModel,
        entries: [UUID: BrowserLayoutStripFit.Entry], fit: BrowserLayoutStripFit
    ) -> some View {
        let motion = lift?.motion ?? landing ?? BrowserLayoutStripLift.Motion()
        let lifting = Lifting(saved: saved, current: current, space: space, shown: entries)
        let chips = Group {
            chips(saved, lifting: lifting, motion: motion, fit: fit)
            if !saved.isEmpty, !current.isEmpty {
                // Stood upright across a bar and flat down a rail, whatever
                // stack holds it.
                (form.isAcross ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))) {
                    Divider()
                }
                .frame(width: form.isAcross ? nil : 24, height: form.isAcross ? 20 : nil)
                .padding(form.isAcross ? .horizontal : .vertical, Self.endInset)
                .modifier(placed(BrowserLayoutStripLift.divider, motion: motion, isChip: true))
            }
            chips(current, lifting: lifting, motion: motion, fit: fit)
        }
        if !form.isAcross {
            VStack(spacing: spacing) { chips }
                .frame(maxWidth: .infinity, alignment: isRail ? .center : .leading)
        } else {
            // The chip a carried chip is held over draws its own parts, and
            // a carried tab rides over them as its favicon, at the pointer,
            // as it does over a row's parts in the sidebar.
            HStack(spacing: spacing) { chips }
                .frame(maxHeight: .infinity)
                .overlay(alignment: .leading) {
                    if hold != nil, let lift, let pointer = lift.pointer, let carried = lifting.rows[lift.rowID],
                        carried.kind == .tab
                    {
                        BrowserLayoutTabChip(
                            model: model, space: space, row: carried, isRail: false, showsTitle: false,
                            opensInRow: true
                        )
                        .frame(width: BrowserLayoutStripFit.minimumShare)
                        .background {
                            CrestSurfaceLayer(
                                shape: RoundedRectangle(cornerRadius: BrowserLayoutPlan.chipRadius, style: .continuous))
                        }
                        .crestElevation(.lifted)
                        .offset(x: pointer - BrowserLayoutStripFit.minimumShare / 2)
                        .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
                .animation(CrestMotion.selection.unlessReducingMotion(reduceMotion), value: hold?.rowID)
                // Chips that come grow in and the rest glide to their new
                // widths; a reorder lands on its own motion.
                .animation(
                    .spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion),
                    value: Set(entries.keys)
                )
                .animation(.spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion), value: fit)
        }
    }

    private func chips(
        _ rows: [SidebarRow], lifting: Lifting, motion: BrowserLayoutStripLift.Motion, fit: BrowserLayoutStripFit
    ) -> some View {
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
            let isCarried = motion.carriedID == row.id
            Group {
                // The window's selection glides to every chip but the
                // carried one, which rides on its own sheet.
                let glides = !isCarried
                if form.isAcross, let entry = lifting.shown[row.id] {
                    BrowserLayoutStripEntry(
                        model: model, space: lifting.space, entry: entry, fit: fit,
                        previous: index > 0 && lift == nil ? rows[index - 1] : nil, motion: motion,
                        isInsideCarried: isCarried, hold: hold, hoveredID: hoveredID, hover: hover,
                        measured: { chipSpans[$0] = $1 }, willClose: { heldFit = fit })
                } else if row.kind == .split {
                    BrowserLayoutSplitChip(
                        model: model, space: lifting.space, row: row, isRail: isRail, glidesSelection: glides)
                } else {
                    BrowserLayoutTabChip(
                        model: model, space: lifting.space, row: row, isRail: isRail, glidesSelection: glides)
                }
            }
            .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
            .id(row.id)
            .background {
                // A carried chip rides on a sheet of its own over the chips it passes.
                if isCarried {
                    CrestSurfaceLayer(
                        shape: RoundedRectangle(cornerRadius: BrowserLayoutPlan.chipRadius, style: .continuous))
                }
            }
            .crestElevation(isCarried ? .lifted : nil)
            // A carried tab gives way to its favicon while a chip's parts
            // are open.
            .opacity(isCarried && hold != nil && row.kind == .tab ? 0 : 1)
            .modifier(
                placed(
                    row.id, motion: motion, isChip: lifting.shown[row.id]?.isOpen != true,
                    showsParts: hold.map { lifting.shown[row.id]?.holds($0.rowID) ?? false } ?? false)
            )
            .highPriorityGesture(carrying(row, lifting: lifting))
        }
    }

    /// An entry of the strip at its place: measured where it stands, and
    /// shifted by the room it makes for a carried chip, or by how far the
    /// carried chip has come. An entry that is a chip, not an open folder's
    /// band, is measured as a chip too.
    private func placed(
        _ id: UUID, motion: BrowserLayoutStripLift.Motion, isChip: Bool, showsParts: Bool = false
    ) -> Placed {
        Placed(
            shift: motion.entries[id] ?? 0, isAcross: form.isAcross, isRaised: motion.raised.contains(id),
            showsParts: showsParts,
            measured: { span in
                spans[id] = span
                if isChip { chipSpans[id] = span }
            })
    }
    private var newTabButton: some View {
        Button(String(localized: "New Tab"), systemImage: "plus", action: model.openNewTab)
            .labelStyle(.iconOnly)
            .buttonStyle(
                CrestChromeButtonStyle(
                    controlSize: CGSize(width: BrowserLayoutGrid.plateHeight, height: BrowserLayoutGrid.plateHeight))
            )
            .help(Text("New Tab"))
    }

    /// New Tab with its name, as tall as a chip.
    private var namedNewTabButton: some View {
        Button(action: model.openNewTab) {
            Label("New Tab", systemImage: "plus")
                .labelStyle(.titleAndIcon)
                .font(.system(size: 12))
                .padding(.horizontal, 10)
                .frame(height: BrowserLayoutGrid.plateHeight)
                .contentShape(.rect)
        }
        .buttonStyle(CrestChromeButtonStyle(controlSize: nil))
        .foregroundStyle(.secondary)
        .help(Text("New Tab"))
    }

    // MARK: - Actions - Carrying

    /// Carries a chip along the strip: its neighbours part around it as it
    /// goes, and it lands in the list and place it is let go in, as a drag
    /// in the sidebar does. Across a bar, held still over the middle of a
    /// tab or a split for a moment, it opens that chip's parts, and lands as
    /// the lit one says; over a closed folder's, it lands inside it.
    private func carrying(_ row: SidebarRow, lifting: Lifting) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: Self.coordinates)
            .onChanged { value in
                let base = lift ?? lifted(row, at: value.startLocation.x, lifting: lifting)
                guard let carried = lifting.rows[base.rowID] else { return }
                guard form.isAcross else {
                    let next = base.carried(value.translation.height)
                    let reorders = next.movesPlace(from: lift)
                    withAnimation(reorders ? .spring(CrestMotion.dragReorderSpring) : nil) { lift = next }
                    return
                }
                let x = value.location.x
                if let hold, hold.contains(x) {
                    self.hold = hold.aimed(at: x)
                } else if hold != nil {
                    hold = nil
                }
                let next = base.carried(value.translation.width, pointer: x).holding(hold != nil)
                let reorders = next.movesPlace(from: lift)
                withAnimation(reorders ? .spring(CrestMotion.dragReorderSpring) : nil) { lift = next }
                if hold == nil { waitToHold(at: x, carrying: carried, lifting: lifting) }
            }
            .onEnded { _ in
                endWaitingToHold()
                guard let carried = lift.flatMap({ lifting.rows[$0.rowID] }) else { return }
                if let hold {
                    self.hold = nil
                    drop(carried, at: hold.landing, in: lifting.space)
                } else {
                    land(carried, in: lifting.space)
                }
            }
    }

    /// The lift of what a press at `x` on `row`'s entry carries: a tab, a
    /// split or a folder in a band, into an open folder's band and out of
    /// it, a folder with its band; the entry's own folder, pressed on its
    /// chip, whole, with its band, along the strip's own line.
    private func lifted(_ row: SidebarRow, at x: CGFloat, lifting: Lifting) -> BrowserLayoutStripLift {
        let pressed = form.isAcross ? lifting.chip(of: row.id, at: x, spans: chipSpans) ?? row.id : row.id
        guard form.isAcross, pressed != row.id || row.kind != .folder else {
            return BrowserLayoutStripLift(
                rowID: row.id, items: lifting.entries.map(BrowserLayoutStripLift.Item.chip), spans: spans,
                placements: lifting.placements, spacing: spacing, bandPadding: 0)
        }
        var chips = chipSpans
        chips[BrowserLayoutStripLift.divider] = spans[BrowserLayoutStripLift.divider]
        return BrowserLayoutStripLift(
            rowID: pressed, items: lifting.items, spans: chips, placements: lifting.placements, spacing: spacing,
            bandPadding: BrowserLayoutStripFit.bandPadding)
    }

    /// Waits for the pointer to hold still at `x` over the middle of a chip,
    /// then opens that chip's parts, as far as the core allows them.
    private func waitToHold(at x: CGFloat, carrying row: SidebarRow, lifting: Lifting) {
        if let restingAt, abs(restingAt - x) <= BrowserLayoutStripHold.stillness { return }
        restingAt = x
        holdWait?.cancel()
        holdWait = Task { @MainActor in
            try? await Task.sleep(for: BrowserLayoutStripHold.delay)
            guard !Task.isCancelled, let lift, lift.rowID == row.id,
                let over = lift.entry(middleAt: x), let target = lifting.rows[over.id],
                let next = held(row, over: target, across: over.span, at: x, in: lifting.space)
            else { return }
            withAnimation(CrestMotion.selection.unlessReducingMotion(reduceMotion)) { hold = next }
        }
    }

    /// What holding `row` still at `x` over `target`'s chip opens, as far
    /// as the core allows: a tab's or a split's parts, or a closed folder
    /// taking it at its end.
    private func held(
        _ row: SidebarRow, over target: SidebarRow, across span: BrowserLayoutStripLift.Span, at x: CGFloat,
        in space: SpaceModel
    ) -> BrowserLayoutStripHold? {
        if target.kind == .folder {
            guard let folder = space.folders.model(target.id), folder.isCollapsed else { return nil }
            let end = SidebarLandingPlace.sidebarListGap(
                SidebarListGap(section: folder.location, folderID: folder.id, beforeRowID: nil, spaceID: nil))
            return BrowserLayoutStripHold(into: folder.id, at: end, over: span) { accepts(row, at: $0, in: space) }
        }
        guard let drop = Self.tabDrop(onto: target, in: space) else { return nil }
        return BrowserLayoutStripHold(drop, rowID: target.id, over: span, at: x) {
            accepts(row, at: $0.landing, in: space)
        }
    }

    private func endWaitingToHold() {
        holdWait?.cancel()
        holdWait = nil
        restingAt = nil
    }

    /// What letting go over the middle of `row` may make: a split or a
    /// folder with a tab, or a split joined at either end; nil for a folder.
    private static func tabDrop(onto row: SidebarRow, in space: SpaceModel) -> BrowserSidebarTabDrop? {
        guard let first = row.members.first else { return nil }
        if row.kind == .split { return .split(row.id, firstTabID: first, count: row.members.count) }
        guard row.kind == .tab else { return nil }
        return .tab(first, folds: space.shownTab(first)?.placement == .current)
    }

    /// Lets the carried chip go: the core files it in the gap it was let go
    /// in, and the chip glides the rest of the way there, or back to its
    /// place when it lands where it stood or the core refuses the move.
    private func land(_ row: SidebarRow, in space: SpaceModel) {
        guard let lift else { return }
        var quiet = Transaction()
        quiet.disablesAnimations = true
        // The core's move goes in the same quiet update, so a chip that
        // changes band leaves the old one at once rather than fading out
        // there while its neighbours wait.
        let landed = withTransaction(quiet) {
            guard let gap = lift.gap, place(row, in: gap, of: space) else { return false }
            landing = lift.landing
            self.lift = nil
            return true
        }
        guard landed else {
            withAnimation(.spring(CrestMotion.dragReorderSpring)) { self.lift = nil }
            return
        }
        Task { @MainActor in
            withAnimation(CrestMotion.dragPreview) { landing = nil }
        }
    }

    /// Lets the carried chip go over the parts of the chip it was held on:
    /// the core makes the split or the folder the lit part says, and the
    /// chip goes into it; one the core refuses glides back to its place.
    private func drop(_ row: SidebarRow, at landing: SidebarLandingPlace, in space: SpaceModel) {
        let placed = place(row, at: landing, of: space)
        withAnimation(placed ? nil : .spring(CrestMotion.dragReorderSpring)) { lift = nil }
    }

    /// Files `row` in `gap` through the core's sidebar drop, and shows the
    /// rule that refused it, as the sidebar does. Answers whether it moved.
    private func place(_ row: SidebarRow, in gap: BrowserLayoutStripLift.Gap, of space: SpaceModel) -> Bool {
        place(
            row,
            at: .sidebarListGap(
                SidebarListGap(
                    section: gap.placement, folderID: gap.folderID, beforeRowID: gap.beforeRowID, spaceID: nil)),
            of: space)
    }

    /// Files `row` at `landing` through the core's sidebar drop, and shows
    /// the rule that refused it, as the sidebar does. Answers whether it
    /// moved.
    private func place(_ row: SidebarRow, at landing: SidebarLandingPlace, of space: SpaceModel) -> Bool {
        let browser = model.browser
        guard let intent = lifting(row, to: landing, in: space) else { return false }
        do {
            _ = try browser.family.commit(intent, from: browser)
            return true
        } catch {
            browser.tabMultiSelection.message = error.placementExplanation
            return false
        }
    }

    /// Whether the core would file `row` at `landing`, asked without
    /// committing.
    private func accepts(_ row: SidebarRow, at landing: SidebarLandingPlace, in space: SpaceModel) -> Bool {
        guard let intent = lifting(row, to: landing, in: space) else { return false }
        return model.browser.family.canSend(intent, from: model.browser)
    }

    /// The core's sidebar drop of `row` at `landing`, the row alone carried.
    private func lifting(_ row: SidebarRow, to landing: SidebarLandingPlace, in space: SpaceModel)
        -> PlaceSidebarLift?
    {
        let browser = model.browser
        let picks: [BrowserSelectionItemID] = row.kind == .folder ? [.folder(row.id)] : row.members.map { .tab($0) }
        guard let request = BrowserSidebarSelection.capture(picks, in: space, of: browser) else { return nil }
        return PlaceSidebarLift(
            workspaceID: browser.family.workspaceID, windowID: browser.windowID, spaceID: space.id,
            selection: request.selection, destination: landing)
    }

    // MARK: - Actions - Fitting

    /// The room the chips share across a strip `width` wide, once its ends,
    /// the line between saved and current tabs where it is `divided`, New
    /// Tab and the room either side of each have theirs.
    /// Whether `spaceID`'s page takes the window's selection: the shown
    /// Space's, outside the editor.
    private func takesSelection(_ spaceID: UUID) -> Bool {
        pages && spaceID == model.browser.shownSpace?.id
    }

    private func room(in width: CGFloat, divided: Bool) -> CGFloat {
        let gutter = BrowserLayoutPlan.gutter
        let divider = divided ? Self.dividerReach + gutter : 0
        return width - 2 * Self.endInset - divider - gutter - BrowserLayoutGrid.plateHeight
    }

    /// What the strip shows for `row`: a folder with what it shows on its
    /// band while open, a split as the person left it, or a tab.
    private func entry(for row: SidebarRow, in space: SpaceModel) -> BrowserLayoutStripFit.Entry {
        if row.kind == .folder, let folder = space.folders.model(row.id) {
            let items = folder.isCollapsed ? [] : space.sidebar.inside(row.id).rows.map { entry(for: $0, in: space) }
            return .folder(
                row, items: items, isOpen: !folder.isCollapsed,
                titledWidth: min(
                    BrowserLayoutStripFit.folderMaximumWidth,
                    BrowserLayoutTabChip.headingWidth(
                        titled: folder.title, count: space.tabIDs(inFolder: row.id).count,
                        holdsShownTab: BrowserLayoutTabChip.shows(row, in: space, of: model),
                        isOpen: !folder.isCollapsed)))
        }
        if row.kind == .split {
            return .split(row, isCollapsed: space.splitGroups.first { $0.id == row.id }?.isCollapsedToIcons ?? false)
        }
        return .tab(row)
    }

    /// The pointer came onto a tab's chip, or left it.
    private func hover(_ id: UUID, _ isOver: Bool) {
        if isOver {
            hoveredID = id
        } else if hoveredID == id {
            hoveredID = nil
        }
    }
}

/// One chip of the tab strip: a tab, a folder or a split.
struct BrowserLayoutTabChip: View {
    // MARK: - Static Variables

    /// A folder's heading across a bar: the size and tracking of its name in
    /// small capitals, the room after it before its tabs while it stands
    /// open, and how far in from that end the line before them stands.
    private static let headingSize: CGFloat = 10.5
    private static let headingTracking: CGFloat = 0.7
    private static let headingOpenEnd: CGFloat = 10
    private static let headingLineInset: CGFloat = 4
    /// How wide the favicon that closes a closed folder's heading stands.
    private static let headingTailWidth: CGFloat = 16
    /// How strongly the line before an open folder's tabs wears its colour,
    /// as the edge round its band does.
    private static let headingLineOpacity = 0.5

    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel
    let row: SidebarRow
    let isRail: Bool
    /// Whether the chip takes the window's selection, which glides to and
    /// from it, rather than drawing its own.
    var glidesSelection = false
    /// Whether the chip shows its title; a chip without is its favicon,
    /// centred.
    var showsTitle = true
    /// Whether a folder's chip opens it in the row, as a bar does, rather
    /// than showing its tabs in a popover.
    var opensInRow = false
    /// Tells the strip a tab of it is closing, so the chips keep their
    /// widths while the pointer stays on it.
    var willClose: () -> Void = {}

    @Environment(\.browserLayoutSelection) private var selection
    @State private var isHovering = false
    @State private var showsFolder = false

    // MARK: - Actions - Presentation

    var body: some View {
        Button(action: activate) {
            label
                .frame(maxWidth: .infinity, alignment: isTitled ? .leading : .center)
                .padding(.leading, isTitled ? 8 : 0)
                .padding(.trailing, isTitled ? (isOpenHeading ? Self.headingOpenEnd : 8) : 0)
                // As tall as a button's plate, so a chip lines up with the
                // buttons in its row.
                .frame(height: BrowserLayoutGrid.plateHeight)
                .frame(width: isRail ? 32 : nil)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The chip's own name, apart from its Close button's.
        .accessibilityLabel(Text(verbatim: title))
        .overlay(alignment: isTitled ? .trailing : .center) {
            if showsClose {
                closeButton.padding(.trailing, isTitled ? 4 : 0)
            }
        }
        // The selection the sidebar's tabs wear, and the ink they read in
        // on it.
        .modifier(
            BrowserTabAppearanceSurface(
                appearance: BrowserDeviceAppearanceStore.shared.tabs, accent: accent, isPinned: false,
                isSelected: look.readsSelected, isHovering: isHovering && !look.readsSelected,
                drawsSelection: look.drawsSurface, cornerRadius: BrowserLayoutPlan.chipRadius)
        )
        .modifier(BrowserSelectedTabRowAppearance(isSelected: look.readsSelected))
        .modifier(
            BrowserLayoutSelectionPlace(
                tabIDs: glidesSelection ? selectionTabIDs : [], cornerRadius: BrowserLayoutPlan.chipRadius,
                accent: accent, isPinned: false)
        )
        .overlay(alignment: .trailing) {
            // A line of the folder's colour stands between an open folder's
            // heading and its tabs.
            if isOpenHeading {
                Rectangle()
                    .fill(folderColor.opacity(Self.headingLineOpacity))
                    .frame(width: 1, height: 16)
                    .padding(.trailing, Self.headingLineInset)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .help(Text(verbatim: title))
        .crestPopover(isPresented: $showsFolder, arrowEdge: isRail ? .trailing : .bottom) {
            BrowserLayoutFolderList(model: model, space: space, folderID: row.id) { showsFolder = false }
        }
        .onHover { isHovering = $0 }
        .contextMenu {
            Group {
                if row.kind == .tab, let tab = space.shownTab(row.id) {
                    BrowserLayoutTabChipMenu(model: model, space: space, tab: tab) { close(row.id) }
                }
            }
            .crestMenuActionLabelStyle()
        }
    }

    @ViewBuilder private var label: some View {
        if isFolderHeading {
            folderHeading
        } else {
            rowLabel
        }
    }

    /// A tab's favicon and title, or a folder's symbol and name with the
    /// chevron of the list it opens.
    private var rowLabel: some View {
        HStack(spacing: 6) {
            icons
                // A narrow shown tab's favicon gives way to Close under the
                // pointer.
                .opacity(showsClose && !isTitled ? 0 : 1)
            if isTitled {
                Text(verbatim: title)
                    .font(.system(size: 12, weight: look.readsSelected || folder != nil ? .semibold : .regular))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.trailing, showsClose ? 16 : 0)
                if row.kind == .folder {
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// A folder's heading across a bar, on its band: its symbol and its name
    /// in small capitals, in its colour, closed by how many tabs it holds,
    /// or by the favicon of the shown tab it holds, while it is closed; its
    /// symbol alone while the chip has no room for its name.
    private var folderHeading: some View {
        HStack(spacing: 6) {
            Image(systemName: folder?.symbol ?? "folder")
                .symbolVariant(.fill)
                .font(.system(size: 13))
                .frame(width: 16, height: 16)
                .overlay(alignment: .bottomTrailing) {
                    // A narrow closed folder that holds the shown tab shows
                    // whose on its symbol.
                    if !isTitled, folder?.isCollapsed == true, let held = heldShownTab {
                        TabStateFaviconView(
                            tab: held, favicons: model.browser.core.state.favicons, profileID: space.profileID,
                            size: 9
                        )
                        .padding(0.5)
                        .background { CrestSurfaceLayer(shape: Circle()) }
                        .offset(x: 4, y: 3)
                    }
                }
            if isTitled {
                Text(verbatim: title)
                    .font(.system(size: Self.headingSize, weight: .heavy))
                    .tracking(Self.headingTracking)
                    .textCase(.uppercase)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if folder?.isCollapsed == true {
                    headingTail
                }
            }
        }
        .foregroundStyle(folderColor)
    }

    /// What closes a closed folder's heading: the favicon of the shown tab
    /// it holds, or how many tabs it holds.
    @ViewBuilder private var headingTail: some View {
        if let held = heldShownTab {
            TabStateFaviconView(
                tab: held, favicons: model.browser.core.state.favicons, profileID: space.profileID, size: 12
            )
            .frame(width: Self.headingTailWidth, height: Self.headingTailWidth)
            .background { CrestSurfaceLayer(shape: Circle()) }
        } else {
            Text(space.tabIDs(inFolder: row.id).count, format: .number)
                .font(.system(size: 11, weight: .bold))
                .monospacedDigit()
        }
    }

    /// Whether the chip shows its title: across a bar with the room for it.
    private var isTitled: Bool { !isRail && showsTitle }

    /// Whether the chip is a folder's heading across a bar, which opens the
    /// folder in the row, and whether that folder stands open.
    private var isFolderHeading: Bool { row.kind == .folder && opensInRow && !isRail }
    private var isOpenHeading: Bool { isFolderHeading && folder?.isCollapsed == false }

    /// Whether the chip offers Close: a tab's under the pointer, and the
    /// shown tab's while it has its title.
    private var showsClose: Bool {
        guard !isRail, row.kind == .tab else { return false }
        return isTitled ? isHovering || (isSelected && opensInRow) : isHovering && isSelected
    }

    @ViewBuilder private var icons: some View {
        if row.kind == .folder {
            Image(systemName: folder?.symbol ?? "folder")
                .font(.system(size: 13))
                .frame(width: 16, height: 16)
        } else {
            HStack(spacing: 2) {
                ForEach(row.members.prefix(isRail ? 1 : 3), id: \.self) { tabID in
                    if let tab = space.shownTab(tabID) {
                        TabStateFaviconView(
                            tab: tab, favicons: model.browser.core.state.favicons, profileID: space.profileID,
                            size: 16)
                    }
                }
            }
        }
    }

    private var closeButton: some View {
        Button(String(localized: "Close Tab"), systemImage: "xmark") { close(row.id) }
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle(controlSize: CGSize(width: 18, height: 18)))
            .font(.system(size: 9, weight: .bold))
    }

    // MARK: - Actions - Reading

    private var folder: FolderStateModel? {
        row.kind == .folder ? space.folders.model(row.id) : nil
    }

    private var folderColor: Color {
        (folder?.displayColor ?? .folderDefault).color
    }

    /// The tab of the folder the window shows, if any.
    private var heldShownTab: TabStateModel? {
        guard let shown = model.browser.windowModel?.shownTabIDs else { return nil }
        return space.tabIDs(inFolder: row.id).first { shown.contains($0) }.flatMap { space.shownTab($0) }
    }

    private var title: String {
        if let folder { return folder.title }
        let titles = row.members.compactMap { space.shownTab($0)?.title }
        return titles.joined(separator: " · ")
    }

    /// Whether the chip shows the window's tab: one of its own, or one in
    /// its folder while the folder stands closed.
    private var isSelected: Bool {
        !isOpenHeading && Self.shows(row, in: space, of: model)
    }

    /// The tabs the chip wears the window's selection for: its own, or a
    /// folder's while it stands closed; an open folder's tabs wear it on
    /// their own chips.
    private var selectionTabIDs: [UUID] {
        guard row.kind == .folder else { return row.members }
        return isOpenHeading ? [] : space.tabIDs(inFolder: row.id)
    }

    /// What the chip draws of the selection: what the window's selection on
    /// its way says, or all of it where the chip shows the window's tab.
    private var look: BrowserSidebarRowLook {
        (glidesSelection ? selection?.look(of: selectionTabIDs) : nil) ?? (isSelected ? .selected : .resting)
    }

    /// The colour the selection wears, as the sidebar's tabs wear it.
    private var accent: Color {
        (BrowserDeviceAppearanceStore.shared.tabs.color ?? space.settings.look.primaryColor).color
    }

    /// How wide a folder's heading across a bar draws with its name: its
    /// symbol and name, then while it is closed the favicon of the shown tab
    /// it holds or the `count` of its tabs, and while it is open the room
    /// before its tabs.
    static func headingWidth(titled title: String, count: Int, holdsShownTab: Bool, isOpen: Bool) -> CGFloat {
        let name = (title.uppercased() as NSString).size(withAttributes: [
            .font: NSFont.systemFont(ofSize: headingSize, weight: .heavy), .kern: headingTracking,
        ])
        let digits = (String(count) as NSString).size(withAttributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold)
        ])
        let tail = isOpen ? 0 : 6 + (holdsShownTab ? headingTailWidth : digits.width.rounded(.up))
        return 8 + 16 + 6 + name.width.rounded(.up) + tail + (isOpen ? headingOpenEnd : 8)
    }

    /// Whether the window shows a tab of `row`: one of its own, or one
    /// inside the folder it is.
    static func shows(_ row: SidebarRow, in space: SpaceModel, of model: BrowserRootModel) -> Bool {
        guard let shown = model.browser.windowModel?.shownTabIDs else { return false }
        if row.kind == .folder {
            return space.tabIDs(inFolder: row.id).contains { shown.contains($0) }
        }
        return row.members.contains { shown.contains($0) }
    }

    // MARK: - Actions - Choosing

    private func activate() {
        if let folder, opensInRow {
            withAnimation(.spring(CrestMotion.selectionGlideSpring)) {
                _ = model.browser.setFolderCollapsed(
                    folder.id, matching: BrowserSpaceRuntimeAssignment(space: space),
                    isCollapsed: !folder.isCollapsed)
            }
            return
        }
        if row.kind == .folder {
            showsFolder.toggle()
            return
        }
        guard let tabID = row.members.first else { return }
        model.browser.selectTab(tabID)
        model.pages.select()
    }

    private func close(_ tabID: UUID) {
        willClose()
        BrowserLayoutTabChipMenu.close(tabID, in: space, of: model)
    }
}

/// A folder's tabs, in the popover its chip opens.
struct BrowserLayoutFolderList: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel
    let folderID: UUID
    let dismiss: () -> Void

    // MARK: - Actions - Presentation

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(space.sidebar.inside(folderID).rows) { row in
                    if row.kind == .split {
                        BrowserLayoutSplitChip(model: model, space: space, row: row, isRail: false)
                            .frame(width: 240)
                    } else {
                        BrowserLayoutTabChip(model: model, space: space, row: row, isRail: false)
                            .frame(width: 240)
                            .simultaneousGesture(TapGesture().onEnded { if row.kind != .folder { dismiss() } })
                    }
                }
            }
            .padding(8)
        }
        .frame(maxHeight: 420)
        .fixedSize(horizontal: true, vertical: false)
    }
}

/// A tab chip's menu in the tab strip: pin or save the tab, or put it back
/// among the open tabs, and close it.
struct BrowserLayoutTabChipMenu: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel
    let tab: TabStateModel
    let close: () -> Void

    private var actions: BrowserTabBatchActions {
        BrowserTabBatchActions(browser: model.browser, spaceAccess: model.spaceAccess)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        if let request {
            if tab.placement == .pinned {
                filing("Unpin Tab", systemImage: "pin.slash", to: .current, request: request)
            } else {
                filing("Pin Tab", systemImage: "pin", to: .pinned, request: request)
            }
            if tab.placement == .saved {
                filing("Unsave Tab", systemImage: "bookmark.slash", to: .current, request: request)
            } else if tab.placement == .current {
                filing("Save Tab", systemImage: "bookmark", to: .saved, request: request)
            }
            Divider()
        }
        Button("Close Tab", systemImage: "xmark", action: close)
    }

    /// The clicked tab alone, whatever the sidebar's selection holds, while
    /// the window shows its Space unlocked.
    private var request: BrowserCapturedSelection? {
        guard
            model.browser.presentedUnlockedSpace(
                matching: BrowserSpaceRuntimeAssignment(space: space), accessController: model.spaceAccess) != nil
        else { return nil }
        return BrowserSidebarSelection.capture([.tab(tab.id)], in: space, of: model.browser)
    }

    private func filing(
        _ title: LocalizedStringKey, systemImage: String, to placement: TabPlacement, request: BrowserCapturedSelection
    ) -> some View {
        let batch = model.browser.filing(request, placement)
        // The window's pinned tabs say so where they have no room for these.
        let isFull = model.browser.pinnedTabsAreFull(adding: batch.pins)
        return Button(isFull ? "Pinned Tabs Is Full" : title, systemImage: systemImage) {
            _ = actions.perform(batch, for: request)
        }
        .disabled(!actions.isAvailable(batch))
    }

    // MARK: - Actions - Closing

    /// Closes a tab of the strip: an open tab archives, and a saved or pinned
    /// tab puts its page away, as closing it in the sidebar does.
    static func close(_ tabID: UUID, in space: SpaceModel, of model: BrowserRootModel) {
        guard let tab = space.shownTab(tabID) else { return }
        guard tab.placement.isDurable else {
            _ = model.browser.closeTab(tabID, in: space.id)
            return
        }
        let assignment = BrowserTabRuntimeAssignment(tabID: tabID, spaceID: space.id, profileID: space.profileID)
        if BrowserDurableTabCloseAction(browser: model.browser, spaceAccess: model.spaceAccess).perform(assignment) {
            model.pages.select()
        }
    }
}
