import SwiftUI

/// The shown Space's open tabs across a bar, or down a rail as icons: a chip
/// for each tab, for each folder, which opens to its tabs, and for each
/// split, which shows its tabs side by side. Open tabs share the room the
/// bar gives them and scroll once they reach their narrowest.
struct BrowserLayoutTabStrip: View {
    // MARK: - Types

    /// The rows the strip shows, in the order it shows them, for a chip
    /// lifted off it.
    private struct Lifting {
        let saved: [SidebarRow]
        let current: [SidebarRow]
        let space: SpaceModel

        /// The strip's entries in order, with the line between the lists
        /// where it shows one.
        var entries: [UUID] {
            let divider = !saved.isEmpty && !current.isEmpty ? [BrowserLayoutStripLift.divider] : []
            return saved.map(\.id) + divider + current.map(\.id)
        }

        /// The list each row stands in.
        var placements: [UUID: TabPlacement] {
            var placements: [UUID: TabPlacement] = [:]
            for row in saved { placements[row.id] = .saved }
            for row in current { placements[row.id] = .current }
            return placements
        }
    }

    /// Where the chip of the tab the window shows lies, which the strip's
    /// one selection glides to: the chip's, or the segment's of a split.
    struct ShownChip: PreferenceKey {
        static var defaultValue: Anchor<CGRect>? { nil }

        static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
            value = value ?? nextValue()
        }
    }

    /// The strip's one selection, under its chips, which glides from the
    /// chip it leaves to the chip the window shows, as the sidebar's
    /// selection glides between its rows.
    private struct ChipSelection: View {
        let anchor: Anchor<CGRect>?
        let glide: Animation?

        var body: some View {
            GeometryReader { proxy in
                let rect = anchor.map { proxy[$0] }
                ZStack(alignment: .topLeading) {
                    if let rect {
                        Color.clear
                            .frame(width: rect.width, height: rect.height)
                            .crestInteractiveSurface(isSelected: true, isHovering: false)
                            .offset(x: rect.minX, y: rect.minY)
                            .transition(.opacity)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .animation(glide, value: rect)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// An entry of the strip measured along it and shifted by `shift`: at
    /// once while it is carried, and with the strip's motion otherwise.
    private struct Placed: ViewModifier {
        let shift: CGFloat
        let isAcross: Bool
        let isCarried: Bool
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
                .zIndex(isCarried ? 1 : 0)
        }
    }

    // MARK: - Static Variables

    /// The narrowest a tab's chip gets before the strip scrolls.
    static let chipMinimumWidth: CGFloat = 92
    /// The widest a tab's chip gets.
    static let chipMaximumWidth: CGFloat = 220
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
    /// The chip landing in its place, and how far it still stands from it.
    @State private var landing: (rowID: UUID, offset: CGFloat)?
    /// Where each entry of the strip stands along it.
    @State private var spans: [UUID: BrowserLayoutStripLift.Span] = [:]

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
        return line {
            ScrollViewReader { reader in
                ScrollView(form.isAcross ? .horizontal : .vertical, showsIndicators: false) {
                    stack(
                        saved: saved, current: current, space: space,
                        width: chipWidth(
                            for: shares(saved) + shares(current), divided: !saved.isEmpty && !current.isEmpty,
                            in: size.width)
                    )
                    .backgroundPreferenceValue(ShownChip.self) {
                        ChipSelection(anchor: $0, glide: CrestMotion.selectionGlide.unlessReducingMotion(reduceMotion))
                    }
                    .coordinateSpace(Self.coordinates)
                    .padding(form.isAcross ? .horizontal : .vertical, Self.endInset)
                    .padding(.horizontal, form.isAcross || isRail ? 0 : BrowserSidebarMetrics.layerInset)
                }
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
    }

    /// The saved tabs and folders, then the current tabs, as the sidebar
    /// lists them, with a line between the two.
    @ViewBuilder private func stack(saved: [SidebarRow], current: [SidebarRow], space: SpaceModel, width: CGFloat)
        -> some View
    {
        let shifts = lift?.shifts() ?? [:]
        let lifting = Lifting(saved: saved, current: current, space: space)
        let chips = Group {
            chips(saved, lifting: lifting, shifts: shifts, width: width)
            if !saved.isEmpty, !current.isEmpty {
                // Stood upright across a bar and flat down a rail, whatever
                // stack holds it.
                (form.isAcross ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))) {
                    Divider()
                }
                .frame(width: form.isAcross ? nil : 24, height: form.isAcross ? 20 : nil)
                .padding(form.isAcross ? .horizontal : .vertical, Self.endInset)
                .modifier(placed(BrowserLayoutStripLift.divider, shift: shifts[BrowserLayoutStripLift.divider]))
            }
            chips(current, lifting: lifting, shifts: shifts, width: width)
        }
        if !form.isAcross {
            VStack(spacing: spacing) { chips }
                .frame(maxWidth: .infinity, alignment: isRail ? .center : .leading)
        } else {
            HStack(spacing: spacing) { chips }
                .frame(maxHeight: .infinity)
        }
    }

    private func chips(_ rows: [SidebarRow], lifting: Lifting, shifts: [UUID: CGFloat], width: CGFloat)
        -> some View
    {
        ForEach(rows) { row in
            Group {
                // The strip draws the selection under its chips but the
                // carried one's, which rides on its own sheet.
                let glides = lift?.rowID != row.id
                if row.kind == .split {
                    // A split takes a chip's width for each of its tabs, up to two.
                    BrowserLayoutSplitChip(
                        model: model, space: lifting.space, row: row, isRail: isRail, glidesSelection: glides
                    )
                    .frame(width: form.isAcross ? width * CGFloat(min(2, max(1, row.members.count))) : nil)
                } else {
                    BrowserLayoutTabChip(
                        model: model, space: lifting.space, row: row, isRail: isRail, glidesSelection: glides
                    )
                    .frame(width: form.isAcross ? width : nil)
                }
            }
            .id(row.id)
            .background {
                // A carried chip rides on a sheet of its own over the chips it passes.
                if lift?.rowID == row.id {
                    CrestSurfaceLayer(shape: RoundedRectangle(cornerRadius: CrestRadius.compact, style: .continuous))
                }
            }
            .crestElevation(lift?.rowID == row.id ? .lifted : nil)
            .modifier(placed(row.id, shift: shifts[row.id]))
            .highPriorityGesture(carrying(row, lifting: lifting))
        }
    }

    /// An entry of the strip at its place: measured where it stands, and
    /// shifted by the room it makes for a carried chip, or by how far the
    /// carried chip has come.
    private func placed(_ id: UUID, shift: CGFloat?) -> Placed {
        let landing = landing?.rowID == id ? landing?.offset : nil
        return Placed(
            shift: shift ?? landing ?? 0, isAcross: form.isAcross, isCarried: lift?.rowID == id,
            measured: { spans[id] = $0 })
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

    // MARK: - Actions - Carrying

    /// Carries a chip along the strip: its neighbours part around it as it
    /// goes, and it lands in the list and place it is let go in, as a drag
    /// in the sidebar does.
    private func carrying(_ row: SidebarRow, lifting: Lifting) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: Self.coordinates)
            .onChanged { value in
                let next =
                    (lift
                    ?? BrowserLayoutStripLift(
                        rowID: row.id, entries: lifting.entries, spans: spans, placements: lifting.placements,
                        spacing: spacing))
                    .carried(form.isAcross ? value.translation.width : value.translation.height)
                let reorders = next.order != lift?.order
                withAnimation(reorders ? .spring(CrestMotion.dragReorderSpring) : nil) { lift = next }
            }
            .onEnded { _ in land(row, in: lifting.space) }
    }

    /// Lets the carried chip go: the core files it in the gap it was let go
    /// in, and the chip glides the rest of the way there, or back to its
    /// place when it lands where it stood or the core refuses the move.
    private func land(_ row: SidebarRow, in space: SpaceModel) {
        guard let lift else { return }
        guard let gap = lift.gap, place(row, in: gap, of: space) else {
            withAnimation(.spring(CrestMotion.dragReorderSpring)) { self.lift = nil }
            return
        }
        var quiet = Transaction()
        quiet.disablesAnimations = true
        withTransaction(quiet) {
            landing = (row.id, lift.landingOffset)
            self.lift = nil
        }
        Task { @MainActor in
            withAnimation(CrestMotion.dragPreview) { landing = nil }
        }
    }

    /// Files `row` in `gap` through the core's sidebar drop, and shows the
    /// rule that refused it, as the sidebar does. Answers whether it moved.
    private func place(_ row: SidebarRow, in gap: BrowserLayoutStripLift.Gap, of space: SpaceModel) -> Bool {
        let browser = model.browser
        let picks: [BrowserSelectionItemID] = row.kind == .folder ? [.folder(row.id)] : row.members.map { .tab($0) }
        guard let request = BrowserSidebarSelection.capture(picks, in: space, of: browser) else { return false }
        let intent = PlaceSidebarLift(
            workspaceID: browser.family.workspaceID, windowID: browser.windowID, spaceID: space.id,
            selection: request.selection,
            destination: .sidebarListGap(
                SidebarListGap(section: gap.placement, folderID: nil, beforeRowID: gap.beforeRowID, spaceID: nil)))
        do {
            _ = try browser.family.commit(intent, from: browser)
            return true
        } catch {
            browser.tabMultiSelection.message = error.placementExplanation
            return false
        }
    }

    /// How many chip widths `rows` take: two for a split of two or more.
    private func shares(_ rows: [SidebarRow]) -> Int {
        rows.reduce(0) { $0 + ($1.kind == .split ? min(2, max(1, $1.members.count)) : 1) }
    }

    /// How wide each chip draws: an equal share of the strip, between the
    /// narrowest and widest a chip gets, once its ends, the line between
    /// saved and current tabs where it is `divided`, New Tab and the room
    /// between them all have theirs.
    private func chipWidth(for count: Int, divided: Bool, in width: CGFloat) -> CGFloat {
        guard count > 0 else { return Self.chipMaximumWidth }
        let gutter = BrowserLayoutPlan.gutter
        let divider = divided ? Self.dividerReach + gutter : 0
        let room = width - 2 * Self.endInset - divider - BrowserLayoutGrid.plateHeight - CGFloat(count) * gutter
        return min(Self.chipMaximumWidth, max(Self.chipMinimumWidth, room / CGFloat(count)))
    }
}

/// One chip of the tab strip: a tab, a folder or a split.
struct BrowserLayoutTabChip: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel
    let row: SidebarRow
    let isRail: Bool
    /// Whether the strip draws the chip's selection, gliding it between
    /// chips, rather than the chip drawing its own.
    var glidesSelection = false

    @State private var isHovering = false
    @State private var showsFolder = false

    // MARK: - Actions - Presentation

    var body: some View {
        Button(action: activate) {
            label
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, isRail ? 0 : 8)
                // As tall as a button's plate, so a chip lines up with the
                // buttons in its row.
                .frame(height: BrowserLayoutGrid.plateHeight)
                .frame(width: isRail ? 32 : nil)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .crestInteractiveSurface(
            isSelected: isSelected && !glidesSelection, isHovering: isHovering && !(isSelected && glidesSelection)
        )
        .anchorPreference(key: BrowserLayoutTabStrip.ShownChip.self, value: .bounds) {
            isSelected && glidesSelection ? $0 : nil
        }
        .overlay(alignment: .trailing) {
            if isHovering, !isRail, row.kind == .tab {
                closeButton.padding(.trailing, 4)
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
        .accessibilityLabel(Text(verbatim: title))
    }

    @ViewBuilder private var label: some View {
        HStack(spacing: 6) {
            icons
            if !isRail {
                Text(verbatim: title)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.trailing, isHovering && row.kind == .tab ? 16 : 0)
                if row.kind == .folder {
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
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

    private var title: String {
        if let folder { return folder.title }
        let titles = row.members.compactMap { space.shownTab($0)?.title }
        return titles.joined(separator: " · ")
    }

    private var isSelected: Bool {
        Self.shows(row, in: space, of: model)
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
        if row.kind == .folder {
            showsFolder.toggle()
            return
        }
        guard let tabID = row.members.first else { return }
        model.browser.selectTab(tabID)
        model.pages.select()
    }

    private func close(_ tabID: UUID) {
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
