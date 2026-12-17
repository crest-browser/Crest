import SwiftUI

/// The shown Space's open tabs across a bar, or down a rail as icons: a chip
/// for each tab, for each folder, which opens to its tabs, and for each
/// split, which shows its tabs side by side. Open tabs share the room the
/// bar gives them and scroll once they reach their narrowest.
struct BrowserLayoutTabStrip: View {
    // MARK: - Static Variables

    /// The narrowest a tab's chip gets before the strip scrolls.
    static let chipMinimumWidth: CGFloat = 92
    /// The widest a tab's chip gets.
    static let chipMaximumWidth: CGFloat = 220

    // MARK: - Variables

    let model: BrowserRootModel
    let form: BrowserLayoutPieceForm

    private var isRail: Bool { form.isRail }

    // MARK: - Actions - Presentation

    var body: some View {
        if let space = model.browser.shownSpace {
            let saved = space.sidebar.section(.saved).rows
            let current = space.sidebar.section(.current).rows
            GeometryReader { proxy in
                ScrollView(form.isAcross ? .horizontal : .vertical, showsIndicators: false) {
                    stack(
                        saved: saved, current: current, space: space,
                        width: chipWidth(for: shares(saved) + shares(current), in: proxy.size.width)
                    )
                    .padding(form.isAcross ? .horizontal : .vertical, 2)
                    .padding(.horizontal, form.isAcross || isRail ? 0 : BrowserSidebarMetrics.layerInset)
                }
            }
            .modifier(SpaceColorScheme(branding: space.settings.look))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Open tabs")
        }
    }

    /// The saved tabs and folders, then the current tabs, as the sidebar
    /// lists them, with a line between the two.
    @ViewBuilder private func stack(saved: [SidebarRow], current: [SidebarRow], space: SpaceModel, width: CGFloat)
        -> some View
    {
        let chips = Group {
            chips(saved, space: space, width: width)
            if !saved.isEmpty, !current.isEmpty {
                Divider()
                    .frame(width: form.isAcross ? nil : 24, height: form.isAcross ? 20 : nil)
                    .padding(form.isAcross ? .horizontal : .vertical, 2)
            }
            chips(current, space: space, width: width)
        }
        if !form.isAcross {
            VStack(spacing: isRail ? BrowserLayoutPlan.gutter : 2) {
                chips
                newTabButton
            }
            .frame(maxWidth: .infinity, alignment: isRail ? .center : .leading)
        } else {
            HStack(spacing: BrowserLayoutPlan.gutter) {
                chips
                newTabButton
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func chips(_ rows: [SidebarRow], space: SpaceModel, width: CGFloat) -> some View {
        ForEach(rows) { row in
            if row.kind == .split {
                // A split takes a chip's width for each of its tabs, up to two.
                BrowserLayoutSplitChip(model: model, space: space, row: row, isRail: isRail)
                    .frame(width: form.isAcross ? width * CGFloat(min(2, max(1, row.members.count))) : nil)
            } else {
                BrowserLayoutTabChip(model: model, space: space, row: row, isRail: isRail)
                    .frame(width: form.isAcross ? width : nil)
            }
        }
    }

    private var newTabButton: some View {
        Button(String(localized: "New Tab"), systemImage: "plus", action: model.openNewTab)
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle(controlSize: CGSize(width: 28, height: 28)))
            .help(Text("New Tab"))
    }

    /// How many chip widths `rows` take: two for a split of two or more.
    private func shares(_ rows: [SidebarRow]) -> Int {
        rows.reduce(0) { $0 + ($1.kind == .split ? min(2, max(1, $1.members.count)) : 1) }
    }

    /// How wide each chip draws: an equal share of the strip, between the
    /// narrowest and widest a chip gets.
    private func chipWidth(for count: Int, in width: CGFloat) -> CGFloat {
        guard count > 0 else { return Self.chipMaximumWidth }
        let room = width - 34 - CGFloat(count) * BrowserLayoutPlan.gutter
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

    @State private var isHovering = false
    @State private var showsFolder = false

    // MARK: - Actions - Presentation

    var body: some View {
        Button(action: activate) {
            label
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, isRail ? 0 : 8)
                .frame(height: 28)
                .frame(width: isRail ? 32 : nil)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .crestInteractiveSurface(isSelected: isSelected, isHovering: isHovering)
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
        return Button(title, systemImage: systemImage) { _ = actions.perform(batch, for: request) }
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
