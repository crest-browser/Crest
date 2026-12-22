import SwiftUI

/// A split in the tab strip: one segment for each of its tabs, side by side
/// as the split shows them, or stacked down a rail. Each segment brings its
/// own tab forward, closes it and offers its tab's menu; the split's own
/// menu, round its segments, separates or closes the whole split, as its
/// header's does in the sidebar.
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
    var fit: LayoutStripFit?
    /// Tells the strip a tab of it is closing, so the chips keep their
    /// widths while the pointer stays on it.
    var willClose: () -> Void = {}
    /// Hears a tab chosen, as the popover that lists the split goes then.
    var didChoose: () -> Void = {}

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
                    .strokeBorder(isShown ? CrestColor.shownGroupBorder : CrestColor.subtleBorder, lineWidth: 1)
            }
            .contextMenu { groupMenu }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Split View"))
        }
    }

    /// The menu the split's header offers in the sidebar, without what edits
    /// it in place.
    @ViewBuilder private var groupMenu: some View {
        if let window = model.browser.windowModel {
            BrowserSidebarSplitGroupContextMenu(
                configuration: BrowserSidebarSplitGroupRowConfiguration(
                    sidebarInteraction: model.sidebarInteraction, groupID: row.id,
                    members: row.members.compactMap { space.shownTab($0) },
                    context: BrowserSidebarListContext.layout(
                        of: space, window: window, in: model, interaction: model.sidebarInteraction),
                    spacePresentation: nil))
        }
    }

    /// The split across a bar: its stacked icons, then its tabs at the
    /// strip's share, or as favicons while it is collapsed, in its outline.
    private func across(_ fit: LayoutStripFit) -> some View {
        HStack(spacing: BrowserLayoutPlan.gutter) {
            BrowserLayoutSplitDeck(
                model: model, space: space, row: row, isCollapsed: isCollapsed, toggle: toggleCollapse
            )
            .frame(width: fit.least)
            segments(fit: fit)
        }
        .padding(.horizontal, fit.bandInset)
        .background {
            // Within the chips' height, as every piece keeps to its row.
            RoundedRectangle(cornerRadius: BrowserLayoutPlan.chipRadius, style: .continuous)
                .strokeBorder(isShown ? CrestColor.shownGroupBorder : CrestColor.subtleBorder, lineWidth: 1.5)
        }
        .animation(.spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion), value: isCollapsed)
        .contextMenu { groupMenu }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Split View"))
    }

    private func segments(fit: LayoutStripFit?) -> some View {
        ForEach(row.members, id: \.self) { tabID in
            if let tab = space.shownTab(tabID) {
                BrowserLayoutSplitSegment(
                    model: model, space: space, tab: tab, isRail: isRail,
                    isFocused: model.browser.selectedTabID(in: space.id) == tabID, glidesSelection: glidesSelection,
                    showsTitle: fit.map { $0.showsTitles && !isCollapsed } ?? true,
                    height: fit == nil ? nil : BrowserLayoutGrid.plateHeight, willClose: willClose,
                    didChoose: didChoose
                )
                .frame(width: fit.map { CGFloat(isCollapsed ? $0.least : $0.share) })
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
