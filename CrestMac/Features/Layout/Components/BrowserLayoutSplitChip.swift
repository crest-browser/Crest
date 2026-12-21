import SwiftUI

/// A split in the tab strip: one segment for each of its tabs, side by side
/// as the split shows them, or stacked down a rail. Each segment brings its
/// own tab forward, closes it and offers its own menu; the group's menu, on
/// any segment, separates or closes the whole split.
///
/// Across a bar the split leads its tabs with its stacked icons inside its
/// outline, as its header does in the sidebar: under the pointer a chevron
/// takes their place, which collapses the split to its tabs' favicons, and
/// opens it again.
struct BrowserLayoutSplitChip: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel
    let row: SidebarRow
    let isRail: Bool
    /// Whether the focused segment takes the window's selection, which
    /// glides to and from it, rather than drawing its own.
    var glidesSelection = false
    /// How the bar's open tabs share its room, for a split across a bar.
    var fit: BrowserLayoutStripFit?
    /// Tells the strip a tab of it is closing, so the chips keep their
    /// widths while the pointer stays on it.
    var willClose: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Actions - Presentation

    var body: some View {
        if let fit {
            across(fit)
        } else {
            Group {
                if isRail {
                    VStack(spacing: 2) { segments(fit: nil) }
                } else {
                    HStack(spacing: 2) { segments(fit: nil) }
                }
            }
            .padding(2)
            .background {
                // Round its segments, two points out.
                RoundedRectangle(cornerRadius: BrowserLayoutPlan.chipRadius + 2, style: .continuous)
                    .strokeBorder(Color.primary.opacity(isShown ? 0.22 : 0.1), lineWidth: 1)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Split View"))
        }
    }

    /// The split across a bar: its stacked icons, then its tabs at the
    /// strip's share, or as favicons while it is collapsed, in its outline.
    private func across(_ fit: BrowserLayoutStripFit) -> some View {
        HStack(spacing: BrowserLayoutStripFit.gap) {
            BrowserLayoutSplitDeck(
                model: model, space: space, row: row, isCollapsed: isCollapsed, toggle: toggleCollapse
            )
            .frame(width: BrowserLayoutStripFit.minimumShare)
            segments(fit: fit)
        }
        .padding(.horizontal, BrowserLayoutStripFit.bandPadding)
        .background {
            // Within the chips' height, as every piece keeps to its row.
            RoundedRectangle(cornerRadius: BrowserLayoutPlan.chipRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(isShown ? 0.22 : 0.1), lineWidth: 1.5)
        }
        .animation(.spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion), value: isCollapsed)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Split View"))
    }

    private func segments(fit: BrowserLayoutStripFit?) -> some View {
        ForEach(row.members, id: \.self) { tabID in
            if let tab = space.shownTab(tabID) {
                BrowserLayoutSplitSegment(
                    model: model, space: space, tab: tab, isRail: isRail,
                    isFocused: model.browser.selectedTabID(in: space.id) == tabID, glidesSelection: glidesSelection,
                    showsTitle: fit.map { $0.showsTitles && !isCollapsed } ?? true,
                    height: fit == nil ? nil : BrowserLayoutGrid.plateHeight, willClose: willClose
                )
                .frame(width: fit.map { isCollapsed ? BrowserLayoutStripFit.minimumShare : $0.share })
                // Each tab stands inside the split's row, which lifts whole.
                .modifier(BrowserLayoutStripRow.member(tabID))
            }
        }
    }

    /// Whether the person collapsed the split to its tabs' favicons.
    private var isCollapsed: Bool {
        space.splitGroups.first { $0.id == row.id }?.isCollapsedToIcons ?? false
    }

    private func toggleCollapse() {
        // A press that lifted the split, or let go of a lift, chooses nothing.
        guard !model.sidebarInteraction.sidebarReorderState.suppressesActivation else { return }
        model.browser.setSplitGroupCollapsedToIcons(
            !isCollapsed, groupID: row.id, matching: BrowserSpaceRuntimeAssignment(space: space))
    }

    /// Whether the window shows this split.
    private var isShown: Bool {
        guard let shown = model.browser.windowModel?.shownTabIDs else { return false }
        return row.members.contains { shown.contains($0) }
    }
}

/// One tab of a split in the tab strip.
struct BrowserLayoutSplitSegment: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel
    let tab: TabStateModel
    let isRail: Bool
    let isFocused: Bool
    var glidesSelection = false
    /// Whether the segment may show its title where it has the room.
    var showsTitle = true
    /// How tall the segment draws, or nil for its own height.
    var height: CGFloat?
    var willClose: () -> Void = {}

    @Environment(\.browserLayoutSelection) private var selection
    @State private var isHovering = false

    private var assignment: BrowserSpaceRuntimeAssignment {
        BrowserSpaceRuntimeAssignment(spaceID: space.id, profileID: space.profileID)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        Button(action: focus) {
            GeometryReader { proxy in
                let isTitled = !isRail && showsTitle && proxy.size.width > 56
                HStack(spacing: 5) {
                    TabStateFaviconView(
                        tab: tab, favicons: model.browser.core.state.favicons, profileID: space.profileID, size: 16
                    )
                    // A narrow shown tab's favicon gives way to Close
                    // under the pointer.
                    .opacity(!isTitled && isHovering && isFocused && !isRail ? 0 : 1)
                    if isTitled {
                        Text(verbatim: tab.title)
                            .font(.system(size: 12, weight: look.readsSelected ? .semibold : .regular))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .padding(.trailing, isHovering && proxy.size.width > 80 ? 16 : 0)
                    }
                }
                .padding(.horizontal, isTitled ? 6 : 0)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: isTitled ? .leading : .center)
            }
            .frame(height: height ?? (isRail ? 28 : 24))
            .frame(width: isRail ? 28 : nil)
            .frame(maxWidth: isRail ? nil : .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: showsTitle ? .trailing : .center) {
            if isHovering, !isRail, showsTitle || isFocused {
                closeButton.padding(.trailing, showsTitle ? 3 : 0)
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
                tabIDs: glidesSelection ? [tab.id] : [], cornerRadius: BrowserLayoutPlan.chipRadius, accent: accent,
                isPinned: false)
        )
        .onHover { isHovering = $0 }
        .help(Text(verbatim: tab.title))
        .contextMenu { menu }
        .accessibilityLabel(Text(verbatim: tab.title))
        .accessibilityAddTraits(isFocused ? .isSelected : [])
    }

    /// What the segment draws of the selection: what the window's selection
    /// on its way says, or all of it where the segment is the split's shown
    /// tab.
    private var look: BrowserSidebarRowLook {
        (glidesSelection ? selection?.look(of: [tab.id]) : nil) ?? (isFocused ? .selected : .resting)
    }

    /// The colour the selection wears, as the sidebar's tabs wear it.
    private var accent: Color {
        (BrowserDeviceAppearanceStore.shared.tabs.color ?? space.settings.look.primaryColor).color
    }

    private var closeButton: some View {
        Button(String(localized: "Close Tab"), systemImage: "xmark", action: close)
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle(controlSize: CGSize(width: 16, height: 16)))
            .font(.system(size: 8, weight: .bold))
    }

    @ViewBuilder private var menu: some View {
        Group {
            Button("Show Tab", systemImage: "rectangle.portrait.and.arrow.forward", action: focus)
            Divider()
            Button(isRail ? "Move Up" : "Move Left", systemImage: isRail ? "arrow.up" : "arrow.left") {
                model.browser.moveSplitMember(tab.id, by: -1, matching: assignment)
            }
            .disabled(!model.browser.canMoveSplitMember(tab.id, by: -1, matching: assignment))
            Button(isRail ? "Move Down" : "Move Right", systemImage: isRail ? "arrow.down" : "arrow.right") {
                model.browser.moveSplitMember(tab.id, by: 1, matching: assignment)
            }
            .disabled(!model.browser.canMoveSplitMember(tab.id, by: 1, matching: assignment))
            Button("Take Out of Split View", systemImage: "rectangle.portrait.on.rectangle.portrait.slash") {
                model.browser.removeTabFromSplit(tab.id, matching: assignment)
            }
            Button("Close Tab", systemImage: "xmark", action: close)
            Divider()
            Button("Separate All Tabs", systemImage: "rectangle.split.2x1.slash") {
                model.browser.dissolveSplit(containing: tab.id, matching: assignment)
            }
        }
        .crestMenuActionLabelStyle()
    }

    // MARK: - Actions - Choosing

    private func focus() {
        // A press that lifted the split, or let go of a lift, chooses nothing.
        guard !model.sidebarInteraction.sidebarReorderState.suppressesActivation else { return }
        model.browser.selectTab(tab.id)
        model.pages.select()
    }

    private func close() {
        willClose()
        BrowserLayoutTabChipMenu.close(tab.id, in: space, of: model)
    }
}

/// A split's stacked icons leading its tabs across a bar: the deck, or the
/// emoji the person chose for the split, and a chevron in its place under
/// the pointer, which collapses the split to its tabs' favicons or opens it
/// again.
struct BrowserLayoutSplitDeck: View {
    // MARK: - Static Variables

    /// How large each card of the deck, or the emoji, draws.
    private static let glyphSize: CGFloat = 14

    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel
    let row: SidebarRow
    let isCollapsed: Bool
    let toggle: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false

    // MARK: - Actions - Presentation

    var body: some View {
        Button(action: toggle) {
            ZStack {
                Group {
                    if let emoji = space.splitGroups.first(where: { $0.id == row.id })?.displayEmojiIcon {
                        Text(emoji)
                            .font(.system(size: Self.glyphSize))
                    } else {
                        BrowserSplitDeck(
                            members: BrowserSplitDeck.members(
                                row.members.compactMap { space.shownTab($0) }, of: row.id,
                                cards: model.browser.windowModel?.cards(in: space.id)),
                            focusedID: model.browser.selectedTabID(in: space.id),
                            favicons: model.browser.core.state.favicons, profileID: space.profileID,
                            glyphSize: Self.glyphSize
                        )
                    }
                }
                .opacity(isHovering ? 0 : 1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isCollapsed || reduceMotion ? 0 : 180))
                    .opacity(isHovering ? 1 : 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(height: BrowserLayoutGrid.plateHeight)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .crestInteractiveSurface(isSelected: false, isHovering: isHovering, cornerRadius: BrowserLayoutPlan.chipRadius)
        .onHover { isHovering = $0 }
        .animation(CrestMotion.disclosure.unlessReducingMotion(reduceMotion), value: isHovering)
        .animation(CrestMotion.disclosure.unlessReducingMotion(reduceMotion), value: isCollapsed)
        .help(Text(isCollapsed ? "Show Tabs" : "Collapse to Icons"))
        .accessibilityLabel(Text(isCollapsed ? "Show Tabs" : "Collapse to Icons"))
    }
}
