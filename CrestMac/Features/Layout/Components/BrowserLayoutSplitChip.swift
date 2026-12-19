import SwiftUI

/// A split in the tab strip: one segment for each of its tabs, side by side
/// as the split shows them, or stacked down a rail. Each segment brings its
/// own tab forward, closes it and offers its own menu; the group's menu, on
/// any segment, separates or closes the whole split.
struct BrowserLayoutSplitChip: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel
    let row: SidebarRow
    let isRail: Bool
    /// Whether the strip draws the focused segment's selection, gliding it
    /// between chips, rather than the segment drawing its own.
    var glidesSelection = false

    // MARK: - Actions - Presentation

    var body: some View {
        Group {
            if isRail {
                VStack(spacing: 2) { segments }
            } else {
                HStack(spacing: 2) { segments }
            }
        }
        .padding(2)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.primary.opacity(isShown ? 0.22 : 0.1), lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Split View"))
    }

    private var segments: some View {
        ForEach(row.members, id: \.self) { tabID in
            if let tab = space.shownTab(tabID) {
                BrowserLayoutSplitSegment(
                    model: model, space: space, tab: tab, isRail: isRail,
                    isFocused: model.browser.selectedTabID(in: space.id) == tabID, glidesSelection: glidesSelection)
            }
        }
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

    @State private var isHovering = false

    private var assignment: BrowserSpaceRuntimeAssignment {
        BrowserSpaceRuntimeAssignment(spaceID: space.id, profileID: space.profileID)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        Button(action: focus) {
            GeometryReader { proxy in
                HStack(spacing: 5) {
                    TabStateFaviconView(
                        tab: tab, favicons: model.browser.core.state.favicons, profileID: space.profileID, size: 16)
                    if !isRail, proxy.size.width > 56 {
                        Text(verbatim: tab.title)
                            .font(.system(size: 12, weight: isFocused ? .semibold : .regular))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .padding(.trailing, isHovering && proxy.size.width > 80 ? 16 : 0)
                    }
                }
                .padding(.horizontal, isRail ? 0 : 6)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: isRail ? .center : .leading)
            }
            .frame(height: isRail ? 28 : 24)
            .frame(width: isRail ? 28 : nil)
            .frame(maxWidth: isRail ? nil : .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .crestInteractiveSurface(
            isSelected: isFocused && !glidesSelection, isHovering: isHovering && !(isFocused && glidesSelection)
        )
        .anchorPreference(key: BrowserLayoutTabStrip.ShownChip.self, value: .bounds) {
            isFocused && glidesSelection ? $0 : nil
        }
        .overlay(alignment: .trailing) {
            if isHovering, !isRail {
                closeButton.padding(.trailing, 3)
            }
        }
        .onHover { isHovering = $0 }
        .help(Text(verbatim: tab.title))
        .contextMenu { menu }
        .accessibilityLabel(Text(verbatim: tab.title))
        .accessibilityAddTraits(isFocused ? .isSelected : [])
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
        model.browser.selectTab(tab.id)
        model.pages.select()
    }

    private func close() {
        BrowserLayoutTabChipMenu.close(tab.id, in: space, of: model)
    }
}
