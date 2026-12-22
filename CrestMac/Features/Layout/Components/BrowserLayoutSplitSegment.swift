import SwiftUI

/// One tab of a split in the tab strip.
struct BrowserLayoutSplitSegment: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel
    let tab: TabStateModel
    let isRail: Bool
    let isFocused: Bool
    var glidesSelection = false
    /// Whether the segment has room for its title.
    var showsTitle = true
    /// How tall the segment draws, or nil for its own height.
    var height: CGFloat?
    var willClose: () -> Void = {}
    var didChoose: () -> Void = {}

    @Environment(\.browserLayoutSelection) private var selection
    @State private var isHovering = false

    // MARK: - Actions - Presentation

    var body: some View {
        Button(action: focus) {
            HStack(spacing: 5) {
                TabStateFaviconView(
                    tab: tab, favicons: model.browser.core.state.favicons, profileID: space.profileID, size: 16
                )
                // A narrow shown tab's favicon gives way to Close under the
                // pointer.
                .opacity(showsClose && !isTitled ? 0 : 1)
                if isTitled {
                    Text(verbatim: tab.title)
                        .font(.system(size: 12, weight: look.readsSelected ? .semibold : .regular))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.trailing, showsClose ? 16 : 0)
                }
            }
            .padding(.horizontal, isTitled ? 6 : 0)
            .frame(maxWidth: isRail ? nil : .infinity, alignment: isTitled ? .leading : .center)
            .frame(width: isRail ? 28 : nil, height: height ?? (isRail ? 28 : 24))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: isTitled ? .trailing : .center) {
            if showsClose {
                BrowserLayoutChipClose(size: 16, close: close)
                    .padding(.trailing, isTitled ? 3 : 0)
            }
        }
        .modifier(
            BrowserLayoutChipSurface(
                space: space, selectionTabIDs: selectionTabIDs, isSelected: isFocused, isHovering: isHovering)
        )
        .onHover { isHovering = $0 }
        .help(Text(verbatim: tab.title))
        .contextMenu { menu }
        .accessibilityLabel(Text(verbatim: tab.title))
    }

    /// What the segment draws of the selection: what the window's selection
    /// on its way says, or all of it where the segment is the split's shown
    /// tab.
    private var look: BrowserSidebarRowLook {
        BrowserLayoutChipSurface.look(of: selectionTabIDs, isSelected: isFocused, in: selection)
    }

    /// The tab, where the segment wears the window's selection.
    private var selectionTabIDs: [UUID] { glidesSelection ? [tab.id] : [] }

    private var isTitled: Bool { !isRail && showsTitle }

    /// Whether the segment offers Close under the pointer: with its title,
    /// or as the split's shown tab.
    private var showsClose: Bool { isHovering && !isRail && (showsTitle || isFocused) }

    /// The menu the tab's row offers in the sidebar, which steps it along
    /// the split or takes it out, without what edits the row in place.
    @ViewBuilder private var menu: some View {
        if let window = model.browser.windowModel {
            let context = BrowserSidebarListContext.layout(
                of: space, window: window, in: model, interaction: model.sidebarInteraction)
            BrowserTabOrganizationMenu(
                tab: tab, context: context,
                assignment: BrowserTabRuntimeAssignment(tabID: tab.id, spaceID: space.id, profileID: space.profileID),
                isLoaded: context.isLoaded(tab.id))
        }
    }

    // MARK: - Actions - Choosing

    private func focus() {
        // A press that lifted the split, or let go of a lift, chooses nothing.
        guard !model.sidebarInteraction.sidebarReorderState.suppressesActivation else { return }
        model.browser.selectTab(tab.id)
        model.pages.select()
        didChoose()
    }

    private func close() {
        willClose()
        BrowserLayoutTabChip.close(tab.id, in: space, of: model)
    }
}
