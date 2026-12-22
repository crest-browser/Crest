import SwiftUI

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
    /// How large a folder's artwork draws, beside a tab's 16-point favicon.
    private static let artworkSize: CGFloat = 14
    private static let artworkWidth: CGFloat = 20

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
    /// Hears a tab chosen, as the popover that lists the chip goes then.
    var didChoose: () -> Void = {}

    @Environment(\.browserLayoutSelection) private var selection
    @State private var isHovering = false
    @State private var showsFolder = false
    /// Whether a folder's chip asks before deleting the folder, which takes
    /// what it holds along.
    @State private var isConfirmingDeletion = false
    /// What the chip's menu is changing of the tab or folder, in a popover.
    @State private var editedField: BrowserLayoutChipEdits.Field?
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
                BrowserLayoutChipClose(size: 18) { close(row.id) }
                    .padding(.trailing, isTitled ? 4 : 0)
            }
        }
        .accessibilityValue(
            folder.map { Text(BrowserChromeAccessibility.folderValue(isExpanded: !$0.isCollapsed)) }
                ?? Text(verbatim: "")
        )
        .modifier(
            BrowserLayoutChipSurface(
                space: space, selectionTabIDs: glidesSelection ? selectionTabIDs : [], isSelected: isSelected,
                isHovering: isHovering)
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
        .modifier(BrowserLayoutChipEditor(edits: edits, field: shownField, anchor: opening))
        .onHover { isHovering = $0 }
        .contextMenu { menu }
        .background {
            if let folder {
                Color.clear
                    .modifier(
                        BrowserFolderDeletionDialog(
                            folder: folder, space: space, isPresented: $isConfirmingDeletion,
                            delete: {
                                _ = model.browser.deleteFolderAndContents(folder.id, matching: assignment)
                            }))
            }
        }
    }

    /// The menu the chip's row offers in the sidebar, a tab's or a
    /// folder's.
    @ViewBuilder private var menu: some View {
        if let context {
            if let folder {
                BrowserFolderOrganizationMenu(
                    folder: folder, context: context, assignment: folderAssignment(folder),
                    createNestedFolder: { nestFolder(in: folder) },
                    renameFolder: { model.sidebarInteraction.beginRenaming(folder: folder.id, in: space) },
                    changeColor: { editedField = .color }, changeIcon: { editedField = .icon },
                    confirmDeletion: { isConfirmingDeletion = true })
            } else if row.kind == .tab, let tab = space.shownTab(row.id) {
                BrowserTabOrganizationMenu(
                    tab: tab, context: context,
                    assignment: BrowserTabRuntimeAssignment(
                        tabID: tab.id, spaceID: space.id, profileID: space.profileID),
                    isLoaded: context.isLoaded(tab.id), renameTab: { editedField = .name },
                    changeIcon: { editedField = .icon })
            }
        }
    }

    @ViewBuilder private var label: some View {
        if isFolderHeading {
            folderHeading
        } else {
            rowLabel
        }
    }

    /// A tab's favicon and title, or a folder's artwork and name with the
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
                    .browserTabResidency(isLoaded: isLoaded)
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

    /// A folder's heading across a bar, on its band: its artwork, and its
    /// name in small capitals in its colour, closed by how many tabs it
    /// holds, where the person has folders say so, or by the favicon of the
    /// shown tab it holds, while it is closed; its artwork alone while the
    /// chip has no room for its name.
    private var folderHeading: some View {
        HStack(spacing: 6) {
            folderArtwork
                .overlay(alignment: .bottomTrailing) {
                    // A narrow closed folder that holds the shown tab shows
                    // whose on its artwork.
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

    /// The folder as the sidebar draws it: the emoji or symbol the person
    /// chose for it, in its colour, open while its tabs show after it.
    private var folderArtwork: some View {
        BrowserFolderArtwork(
            symbol: folder?.displaySymbol ?? "folder", color: folder?.displayColor ?? .folderDefault,
            isExpanded: isOpenHeading
        )
        .font(.system(size: Self.artworkSize))
        .frame(width: Self.artworkWidth, height: 16)
        .accessibilityHidden(true)
    }

    /// What closes a closed folder's heading: the favicon of the shown tab
    /// it holds, or how many tabs it holds, where folders say so.
    @ViewBuilder private var headingTail: some View {
        if let held = heldShownTab {
            TabStateFaviconView(
                tab: held, favicons: model.browser.core.state.favicons, profileID: space.profileID, size: 12
            )
            .frame(width: Self.headingTailWidth, height: Self.headingTailWidth)
            .background { CrestSurfaceLayer(shape: Circle()) }
        } else if let folder, Self.showsCount(of: folder) {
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
            folderArtwork
        } else {
            HStack(spacing: 2) {
                ForEach(row.members.prefix(isRail ? 1 : 3), id: \.self) { tabID in
                    if let tab = space.shownTab(tabID) {
                        TabStateFaviconView(
                            tab: tab, favicons: model.browser.core.state.favicons, profileID: space.profileID,
                            size: 16
                        )
                        .browserTabResidency(isLoaded: context?.isLoaded(tabID) ?? true)
                    }
                }
            }
        }
    }

    // MARK: - Actions - Reading

    private var folder: FolderStateModel? {
        row.kind == .folder ? space.folders.model(row.id) : nil
    }

    /// What the chip's row knows and acts through in the sidebar.
    private var context: BrowserSidebarListContext? {
        model.browser.windowModel.map {
            .layout(of: space, window: $0, in: model, interaction: model.sidebarInteraction)
        }
    }

    private var assignment: BrowserSpaceRuntimeAssignment { BrowserSpaceRuntimeAssignment(space: space) }

    private func folderAssignment(_ folder: FolderStateModel) -> BrowserFolderRuntimeAssignment {
        BrowserFolderRuntimeAssignment(folderID: folder.id, spaceID: space.id, profileID: space.profileID)
    }

    /// Whether the chip's tab holds a page in this window; a folder's chip
    /// always reads as one that does.
    private var isLoaded: Bool {
        row.kind == .folder || row.members.contains { context?.isLoaded($0) ?? true }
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
        if let folder { return folder.shownTitle }
        let state = isLoaded ? model.browser.core.state : nil
        return row.members.compactMap { space.shownTab($0)?.shownTitle(in: state) }.joined(separator: " · ")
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
        BrowserLayoutChipSurface.look(
            of: glidesSelection ? selectionTabIDs : [], isSelected: isSelected, in: selection)
    }

    /// Whether `folder`'s heading says how many tabs it holds, as the
    /// person has the sidebar's folders, or groups, do.
    private static func showsCount(of folder: FolderStateModel) -> Bool {
        BrowserDeviceAppearanceStore.shared[keyPath: folder.kind.showsTabCounts]
    }

    /// How wide the heading of `folder`, the folder `row` is, draws across a
    /// bar with its name: its artwork and name, then while it is closed the
    /// favicon of the shown tab it holds or the count of its tabs, where it
    /// says so, and while it is open the room before its tabs.
    static func headingWidth(
        of folder: FolderStateModel, row: SidebarRow, in space: SpaceModel, of model: BrowserRootModel
    ) -> CGFloat {
        let name = (folder.shownTitle.uppercased() as NSString).size(withAttributes: [
            .font: NSFont.systemFont(ofSize: headingSize, weight: .heavy), .kern: headingTracking,
        ])
        let start = 8 + artworkWidth + 6 + name.width.rounded(.up)
        guard folder.isCollapsed else { return start + headingOpenEnd }
        if shows(row, in: space, of: model) { return start + 6 + headingTailWidth + 8 }
        guard showsCount(of: folder) else { return start + 8 }
        let count = (String(space.tabIDs(inFolder: folder.id).count) as NSString).size(withAttributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold)
        ])
        return start + 6 + count.width.rounded(.up) + 8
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

    // MARK: - Actions - Editing

    /// What the chip's menu changes of its tab or folder.
    private var edits: BrowserLayoutChipEdits? {
        if let folder { return .folder(folder, in: space, of: model.browser) }
        guard row.kind == .tab else { return nil }
        return space.shownTab(row.id).map { .tab($0, in: space, of: model.browser) }
    }

    /// What the chip changes now: what its menu asked for, or a folder's name
    /// while the window asks for it, as it does for one just made.
    private var shownField: Binding<BrowserLayoutChipEdits.Field?> {
        Binding {
            isNamingFolder ? .name : editedField
        } set: { field in
            if field == nil, isNamingFolder { model.sidebarInteraction.editingFolderRequest = nil }
            editedField = field
        }
    }

    private var isNamingFolder: Bool {
        folder.map { model.sidebarInteraction.editingFolderRequest == folderAssignment($0) } ?? false
    }

    /// Makes a folder inside `folder`, shows it there and asks for its name.
    private func nestFolder(in folder: FolderStateModel) {
        guard let nestedID = model.browser.addFolder(parentID: folder.id, matching: assignment) else { return }
        if opensInRow {
            model.browser.setFolderCollapsed(folder.id, matching: assignment, isCollapsed: false)
        } else {
            showsFolder = true
        }
        model.sidebarInteraction.beginRenaming(folder: nestedID, in: space)
    }

    // MARK: - Actions - Choosing

    private func activate() {
        // A press that lifted the chip, or let go of a lift, chooses nothing.
        guard !model.sidebarInteraction.sidebarReorderState.suppressesActivation else { return }
        if let folder, opensInRow {
            withAnimation(.spring(CrestMotion.selectionGlideSpring)) {
                _ = model.browser.setFolderCollapsed(
                    folder.id, matching: assignment, isCollapsed: !folder.isCollapsed)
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
        didChoose()
    }

    private func close(_ tabID: UUID) {
        willClose()
        Self.close(tabID, in: space, of: model)
    }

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
