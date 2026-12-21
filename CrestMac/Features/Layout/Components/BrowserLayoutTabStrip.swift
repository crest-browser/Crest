import SwiftUI

/// The shown Space's open tabs across a bar, or down a rail as icons: a chip
/// for each tab, for each folder, which opens to its tabs, and for each
/// split, which shows its tabs side by side. Across a bar the tabs share its
/// room as `BrowserLayoutStripFit` says, a folder opens in the row on its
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
    /// The fit the chips keep after a Close, until the pointer leaves the
    /// strip, so the next Close lands under it.
    @State private var heldFit: BrowserLayoutStripFit?
    /// The tab chip the pointer is over, which wears a plate.
    @State private var hoveredID: UUID?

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
                .padding(form.isAcross ? .horizontal : .vertical, Self.endInset)
                .padding(.horizontal, form.isAcross || isRail ? 0 : BrowserSidebarMetrics.layerInset)
                .modifier(BrowserLayoutSidewaysWheel())
                .modifier(BrowserLayoutSelectionRoom())
            }
            .modifier(
                BrowserLayoutStripRegion(
                    arrangement: form.isAcross ? .chipsAcross : .chipsDown, spacing: spacing,
                    arrivingLength: (form.isAcross ? fit.share : BrowserLayoutGrid.plateHeight) + spacing,
                    space: space, reorder: reorder, isActive: takesSelection(space.id))
            )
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
    /// lists them, with a line between the two; each list a zone a lift
    /// aims into.
    @ViewBuilder private func stack(
        saved: [SidebarRow], current: [SidebarRow], space: SpaceModel,
        entries: [UUID: BrowserLayoutStripFit.Entry], fit: BrowserLayoutStripFit
    ) -> some View {
        let chips = Group {
            if !saved.isEmpty {
                list(saved, in: .saved, space: space, entries: entries, fit: fit)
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
                list(current, in: .current, space: space, entries: entries, fit: fit)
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
                    value: Set(entries.keys)
                )
                .animation(.spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion), value: fit)
        }
    }

    /// The chips of the list `placement` of the strip's own line, `rows`,
    /// laid along the strip as the zone that list is.
    private func list(
        _ rows: [SidebarRow], in placement: TabPlacement, space: SpaceModel,
        entries: [UUID: BrowserLayoutStripFit.Entry], fit: BrowserLayoutStripFit
    ) -> some View {
        (form.isAcross ? AnyLayout(HStackLayout(spacing: spacing)) : AnyLayout(VStackLayout(spacing: spacing))) {
            chips(rows, space: space, entries: entries, fit: fit)
        }
        .modifier(BrowserLayoutStripZone.list(.tabs(placement: placement, folderID: nil)))
        // The list holding the chip whose parts a lift lights draws over the
        // other, which the parts may reach across.
        .zIndex(holdsParts(rows, entries: entries) ? 1 : 0)
    }

    private func chips(
        _ rows: [SidebarRow], space: SpaceModel, entries: [UUID: BrowserLayoutStripFit.Entry],
        fit: BrowserLayoutStripFit
    ) -> some View {
        let hides = { (row: SidebarRow) in
            takesSelection(space.id)
                && reorder.state.hidesRow(
                    BrowserLayoutStripHolder.itemID(of: row), in: BrowserSpaceRuntimeAssignment(space: space))
        }
        return ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
            Group {
                if form.isAcross, let entry = entries[row.id] {
                    BrowserLayoutStripEntry(
                        model: model, space: space, entry: entry, fit: fit, previous: index > 0 ? rows[index - 1] : nil,
                        isInsideCarried: false, hoveredID: hoveredID, hover: hover, willClose: { heldFit = fit })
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

    /// Whether one of `rows`, or a chip on its band, is the chip whose parts
    /// a lift lights.
    private func holdsParts(_ rows: [SidebarRow], entries: [UUID: BrowserLayoutStripFit.Entry]) -> Bool {
        guard let rowID = reorder.state.tabDropHighlight?.rowID.rowID else { return false }
        return rows.contains { entries[$0.id]?.holds(rowID) == true }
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
    /// Where the chip stands, which a folder's popover opens from toward the
    /// window's free room.
    @State private var opening = BrowserLayoutAnchor()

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
        .background { BrowserLayoutAnchorHost(anchor: opening) }
        .crestPopover(isPresented: $showsFolder, arrowEdge: opening.openingEdge) {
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
        // A press that lifted the chip, or let go of a lift, chooses nothing.
        guard !model.sidebarInteraction.sidebarReorderState.suppressesActivation else { return }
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
        // The popover's chips stand apart from the strip's carry.
        .environment(\.browserLayoutStripHolder, nil)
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
