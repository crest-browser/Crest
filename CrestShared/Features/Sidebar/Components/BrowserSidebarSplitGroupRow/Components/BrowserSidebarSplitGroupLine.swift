import SwiftUI

/// A split as one row of a pointer sidebar, as a tab holding tabs: each of
/// its tabs side by side, each the same tab row the rest of the list draws,
/// so a tab is focused, closed or dragged out of the split as anywhere else.
/// While the pointer is over the row's leading end, a small chevron shows at
/// the row's very edge, in the first tab's inset and clear of its favicon and
/// title: a click opens the split out into a list, a drag carries it whole,
/// and its menu holds the split's actions.
struct BrowserSidebarSplitGroupLine: View {
    // MARK: - Variables

    let configuration: BrowserSidebarSplitGroupRowConfiguration
    let interaction: BrowserSidebarSplitGroupRowInteractionContext

    @Environment(\.sidebarRowContentIndent) private var folderIndent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsChevron = false
    private var tabScale: Double { BrowserDeviceAppearanceStore.shared.tabScale }

    var body: some View {
        BrowserSidebarSplitGroupSections(leadingIndent: folderIndent) {
            // Each member keeps its own identity, as an opened split's do.
            ForEach(configuration.members, id: \.id) { member in
                BrowserSidebarTabRow(tab: member, context: configuration.context, isSplitGroupMember: true)
                    .equatable()
                    .id(member.id)
                    // The first tab moves its favicon in past the folders
                    // around the split, as a tab of its own does; the others
                    // start theirs at their own leading edge.
                    .environment(
                        \.sidebarRowContentIndent, member.id == configuration.members.first?.id ? folderIndent : 0)
            }
        }
        .overlay(alignment: .leading) {
            // The row's leading end, through the first tab's favicon, shows
            // the chevron while the pointer is over it.
            disclosure
                .frame(width: chevronReach, alignment: .leading)
                .frame(maxHeight: .infinity)
                .modifier(BrowserPlatformRowHoverModifier(isHovering: $showsChevron))
        }
    }

    /// The chevron, at the row's edge in the first tab's inset, in that tab's
    /// ink. It takes clicks only while it shows, so the rest of the time the
    /// inset is the tab's as any row's is.
    private var disclosure: some View {
        Button(action: open) {
            Image(systemName: "chevron.right")
                .font(.system(size: chevronSize, weight: .bold))
                .foregroundStyle(.secondary)
                .modifier(BrowserSelectedTabRowAppearance(isSelected: firstTabIsShown))
                .scaleEffect(showsChevron ? 1 : CrestMotion.entranceScale)
                .opacity(showsChevron ? 1 : 0)
                .frame(width: chevronColumn)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
                .browserIconCustomizationPopover(
                    BrowserIconCustomizationPresentation(
                        isPresented: interaction.isChoosingIcon,
                        title: "Split View Icon",
                        currentEmoji: configuration.emojiIcon,
                        showsReset: configuration.emojiIcon != nil,
                        resetTitle: "Use Stacked Icons",
                        setEmoji: interaction.setEmojiIcon,
                        reset: interaction.resetIcon
                    )
                )
        }
        .buttonStyle(.crestDisclosure)
        .modifier(
            BrowserPlatformRowAuxiliaryClickModifier(
                perform: configuration.canClose ? interaction.closeSplit : nil
            )
        )
        .accessibilityLabel(configuration.shownTitle)
        .accessibilityValue(BrowserChromeAccessibility.folderValue(isExpanded: false))
        .accessibilityHint("Lists this Split View's tabs")
        .accessibilityAddTraits(configuration.isPresented ? .isSelected : [])
        .browserSplitGroupDraggable(
            item: configuration.dragItem,
            members: configuration.members,
            favicons: configuration.context.favicons,
            placement: configuration.placement,
            folderID: configuration.folderID,
            reorder: configuration.reorderContext,
            isEnabled: configuration.isAvailableForDisplay && configuration.capabilities.supportsOrganization,
            requiresSelectedSpace: true
        )
        .contextMenu {
            if configuration.capabilities.supportsOrganization {
                BrowserSidebarSplitGroupContextMenu(configuration: configuration, interaction: interaction)
                    .tint(.primary)
                    .onAppear {
                        configuration.sidebarInteraction.sidebarReorderState.yieldToCompetingInteraction()
                    }
            }
        }
        .allowsHitTesting(showsChevron)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: showsChevron)
    }

    // MARK: - Actions - Layout

    /// Whether the window shows the first tab, whose selected plate the
    /// chevron stands on.
    private var firstTabIsShown: Bool {
        configuration.members.first.map { configuration.context.shows($0.id) } ?? false
    }

    /// The inset a tab keeps before its favicon, which the chevron stands in.
    private var chevronColumn: CGFloat {
        configuration.tabRowMetrics.contentLeadingInset
    }

    /// How far into the row the pointer shows the chevron: through the first
    /// tab's favicon.
    private var chevronReach: CGFloat {
        folderIndent + chevronColumn + configuration.metrics.headerGlyphSize * 1.5
            * BrowserSidebarDensity(tabScale).contentScale
    }

    private var chevronSize: CGFloat {
        configuration.metrics.headerGlyphSize * 0.6 * BrowserSidebarDensity(tabScale).contentScale
    }

    // MARK: - Actions - Opening

    /// Opens the split out into a list with a folder's own motion, unless the
    /// click ended a drag.
    private func open() {
        guard !configuration.sidebarInteraction.sidebarReorderState.suppressesActivation else { return }
        withAnimation(CrestMotion.disclosure.unlessReducingMotion(reduceMotion)) {
            interaction.toggleCollapse()
        }
    }
}
