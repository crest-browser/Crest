import SwiftUI

/// The shown Space's open tabs across a bar, or down a rail as icons: a chip
/// for each tab, for each folder, which opens to its tabs, and for each
/// split, which shows its tabs side by side. Across a bar the tabs share its
/// room as the core fits them, `FitOpenTabs`, a folder opens in the row on its
/// band, and the strip scrolls once its chips reach their narrowest; after a
/// Close the chips keep their widths while the pointer stays on the strip.
///
/// The shown Space's strip holds its chips in the window's shared carry, as
/// the sidebar holds its rows: a chip lifts as the sidebar's rows do, and a
/// lift from anywhere aims into the strip, its chips stepping aside where
/// the core places them.
struct BrowserLayoutTabStrip: View {
    // MARK: - Static Variables

    /// How far the strip holds its entries in from its ends.
    private static let endInset: CGFloat = 2
    /// How far the line between saved and current tabs reaches along a
    /// row: the line and the room either side of it.
    private static let dividerReach: CGFloat = 1 + 2 * endInset

    // MARK: - Variables

    let model: BrowserRootModel
    let form: BrowserLayoutPieceForm
    /// Whether each Space a swipe has in view pages through the strip, as
    /// it does outside the editor.
    var pages = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The fit the shown Space's chips keep after a Close, until the pointer
    /// leaves the strip, so the next Close lands under it.
    @State private var heldFit: LayoutStripFit?
    @State private var hover = BrowserLayoutStripHover()

    private var isRail: Bool { form.isRail }

    /// The room the strip leaves between its entries.
    private var spacing: CGFloat { form.isAcross || isRail ? BrowserLayoutPlan.gutter : 2 }

    /// The window's shared carry, which the strip's chips take part in.
    private var reorder: BrowserSidebarReorderContext {
        BrowserSidebarReorderContext(
            browser: model.browser, spaceAccess: model.spaceAccess, state: model.sidebarInteraction.sidebarReorderState)
    }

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
        .onHover { isOver in
            guard !isOver, heldFit != nil else { return }
            withAnimation(.spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion)) {
                heldFit = nil
            }
        }
        // The widths were another Space's chips'.
        .onChange(of: shownID) { heldFit = nil }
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
        let items = form.isAcross ? (saved + current).map { item(for: $0, in: space) } : []
        let held = takesSelection(space.id) ? heldFit : nil
        let fit = held ?? fit(of: items, room: room(in: size.width, divided: !saved.isEmpty && !current.isEmpty))
        return line {
            if form.isAcross, saved.isEmpty, current.isEmpty {
                // An empty Space's strip offers a tab at its start, named, as
                // the sidebar's New Tab row does.
                namedNewTabButton
                    .padding(.horizontal, Self.endInset)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                tabs(of: space, saved: saved, current: current, items: items, fit: fit, shownRowID: shownRowID)
            }
        }
    }

    /// The strip's chips, which scroll past their narrowest, then New Tab.
    @ViewBuilder private func tabs(
        of space: SpaceModel, saved: [SidebarRow], current: [SidebarRow], items: [BrowserLayoutStripItem],
        fit: LayoutStripFit, shownRowID: UUID?
    ) -> some View {
        ScrollViewReader { reader in
            ScrollView(form.isAcross ? .horizontal : .vertical, showsIndicators: false) {
                stack(
                    saved: saved, current: current, space: space,
                    // A tab moving between the lists may show in both for a
                    // moment.
                    items: Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }), fit: fit
                )
                // The window's selection on its way, under the chips.
                .background { BrowserLayoutSelectionSlice() }
                .padding(form.isAcross ? .horizontal : .vertical, Self.endInset)
                .padding(.horizontal, form.isAcross || isRail ? 0 : BrowserSidebarMetrics.layerInset)
                .modifier(BrowserLayoutSidewaysWheel())
                .modifier(BrowserLayoutSelectionRoom())
            }
            .modifier(
                BrowserLayoutStripRegion(
                    arrangement: form.isAcross ? .chipsAcross : .chipsDown, spacing: spacing,
                    arrivingLength: (form.isAcross ? CGFloat(fit.share) : BrowserLayoutGrid.plateHeight) + spacing,
                    space: space, reorder: reorder, isActive: takesSelection(space.id))
            )
            .modifier(BrowserLayoutPlainScrollEdges())
            .modifier(BrowserLayoutStripEnds(isAcross: form.isAcross))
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
    /// lists them, with a line between the two; each list a zone a lift
    /// aims into.
    @ViewBuilder private func stack(
        saved: [SidebarRow], current: [SidebarRow], space: SpaceModel,
        items: [UUID: BrowserLayoutStripItem], fit: LayoutStripFit
    ) -> some View {
        let chips = Group {
            if !saved.isEmpty {
                list(saved, in: .saved, space: space, items: items, fit: fit)
            }
            if !saved.isEmpty, !current.isEmpty {
                // Stood upright across a bar and flat down a rail, whatever
                // stack holds it.
                (form.isAcross ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))) {
                    Divider()
                }
                .frame(width: form.isAcross ? nil : 24, height: form.isAcross ? 20 : nil)
                .padding(form.isAcross ? .horizontal : .vertical, Self.endInset)
                .modifier(BrowserLayoutStripMark())
            }
            if !current.isEmpty {
                list(current, in: .current, space: space, items: items, fit: fit)
            }
        }
        if !form.isAcross {
            VStack(spacing: spacing) { chips }
                .frame(maxWidth: .infinity, alignment: isRail ? .center : .leading)
        } else {
            HStack(spacing: spacing) { chips }
                .frame(maxHeight: .infinity)
                // Chips that come grow in and the rest glide to their new
                // widths; a reorder lands on the carry's own motion.
                .animation(
                    .spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion),
                    value: Set(items.keys)
                )
                .animation(.spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion), value: fit)
        }
    }

    /// The chips of the list `placement` of the strip's own line, `rows`,
    /// laid along the strip as the zone that list is.
    private func list(
        _ rows: [SidebarRow], in placement: TabPlacement, space: SpaceModel,
        items: [UUID: BrowserLayoutStripItem], fit: LayoutStripFit
    ) -> some View {
        (form.isAcross ? AnyLayout(HStackLayout(spacing: spacing)) : AnyLayout(VStackLayout(spacing: spacing))) {
            chips(rows, space: space, items: items, fit: fit)
        }
        .modifier(BrowserLayoutStripZone.list(.tabs(placement: placement, folderID: nil)))
        // The list holding the chip whose parts a lift lights draws over the
        // other, which the parts may reach across.
        .zIndex(holdsParts(rows, items: items) ? 1 : 0)
    }

    private func chips(
        _ rows: [SidebarRow], space: SpaceModel, items: [UUID: BrowserLayoutStripItem], fit: LayoutStripFit
    ) -> some View {
        let hides = { (row: SidebarRow) in
            takesSelection(space.id)
                && reorder.state.hidesRow(
                    BrowserLayoutStripHolder.itemID(of: row), in: BrowserSpaceRuntimeAssignment(space: space))
        }
        return ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
            Group {
                if form.isAcross, let item = items[row.id] {
                    BrowserLayoutStripEntry(
                        model: model, space: space, item: item, fit: fit, previous: index > 0 ? rows[index - 1] : nil,
                        isInsideCarried: false, hover: hover, willClose: { heldFit = fit })
                } else if row.kind == .split {
                    // The window's selection glides to every chip but a
                    // carried one.
                    BrowserLayoutSplitChip(
                        model: model, space: space, row: row, isRail: isRail, glidesSelection: !hides(row)
                    )
                    .modifier(BrowserLayoutStripRow.chip(row))
                    .modifier(BrowserLayoutStripStep(row))
                } else {
                    BrowserLayoutTabChip(
                        model: model, space: space, row: row, isRail: isRail, glidesSelection: !hides(row)
                    )
                    // A folder's chip takes a lift inside it.
                    .modifier(row.kind == .folder ? BrowserLayoutStripZone.folder(row.id) : .nowhere)
                    .modifier(BrowserLayoutStripRow.chip(row))
                    .modifier(BrowserLayoutStripStep(row))
                }
            }
            .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
            .id(row.id)
        }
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

    // MARK: - Actions - Fitting

    /// Whether `spaceID`'s page takes the window's selection and the shared
    /// carry: the shown Space's, outside the editor.
    private func takesSelection(_ spaceID: UUID) -> Bool {
        pages && spaceID == model.browser.shownSpace?.id
    }

    /// How `items` share `room` across the bar, as the core fits them.
    private func fit(of items: [BrowserLayoutStripItem], room: CGFloat) -> LayoutStripFit {
        (try? model.browser.core.query(FitOpenTabs(entries: items.map(\.entry), room: Double(room))))
            ?? LayoutStripFit(share: 0, showsTitles: false, least: 0, bandInset: 0, headings: [])
    }

    /// The room the chips share across a strip `width` wide, once its ends,
    /// the line between saved and current tabs where it is `divided`, New
    /// Tab and the room either side of each have theirs.
    private func room(in width: CGFloat, divided: Bool) -> CGFloat {
        let gutter = BrowserLayoutPlan.gutter
        let divider = divided ? Self.dividerReach + gutter : 0
        return width - 2 * Self.endInset - divider - gutter - BrowserLayoutGrid.plateHeight
    }

    /// What the strip shows for `row`: a folder with what it shows on its
    /// band while open, a split as the person left it, or a tab.
    private func item(for row: SidebarRow, in space: SpaceModel) -> BrowserLayoutStripItem {
        if row.kind == .folder, let folder = space.folders.model(row.id) {
            let items = folder.isCollapsed ? [] : space.sidebar.inside(row.id).rows.map { item(for: $0, in: space) }
            return .folder(
                row, items: items, isOpen: !folder.isCollapsed,
                titledWidth: BrowserLayoutTabChip.headingWidth(
                    titled: folder.title, count: space.tabIDs(inFolder: row.id).count,
                    holdsShownTab: BrowserLayoutTabChip.shows(row, in: space, of: model),
                    isOpen: !folder.isCollapsed))
        }
        if row.kind == .split {
            return .split(row, isCollapsed: space.splitGroups.first { $0.id == row.id }?.isCollapsedToIcons ?? false)
        }
        return .tab(row)
    }

    /// Whether one of `rows`, or a chip on its band, is the chip whose parts
    /// a lift lights.
    private func holdsParts(_ rows: [SidebarRow], items: [UUID: BrowserLayoutStripItem]) -> Bool {
        guard let rowID = reorder.state.tabDropHighlight?.rowID.rowID else { return false }
        return rows.contains { items[$0.id]?.holds(rowID) == true }
    }
}
