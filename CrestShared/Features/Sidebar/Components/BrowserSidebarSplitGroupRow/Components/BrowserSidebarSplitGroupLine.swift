import SwiftUI

/// A split as one row of a pointer sidebar, as a tab holding tabs: its
/// stacked icons in the symbol column, then each of its tabs side by side,
/// each the same tab row the rest of the list draws, so a tab is focused,
/// closed or dragged out of the split as anywhere else. The stacked icons
/// carry the group: a click opens the split out into a list, a drag carries
/// it whole, and its menu holds the split's actions.
struct BrowserSidebarSplitGroupLine: View {
    // MARK: - Variables

    let configuration: BrowserSidebarSplitGroupRowConfiguration
    let interaction: BrowserSidebarSplitGroupRowInteractionContext

    @Environment(\.sidebarRowContentIndent) private var folderIndent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var tabScale: Double { BrowserDeviceAppearanceStore.shared.tabScale }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: open) {
                BrowserSidebarSplitGroupDisclosure(configuration: configuration, glyphSize: chevronSize)
                    .frame(width: columnWidth)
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
                    .frame(maxHeight: .infinity)
                    .padding(.leading, leadingInset)
                    .contentShape(.rect)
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

            // Each member keeps its own identity, as an opened split's do.
            ForEach(configuration.members, id: \.id) { member in
                BrowserSidebarTabRow(tab: member, context: configuration.context, isSplitGroupMember: true)
                    .equatable()
                    .id(member.id)
                    .frame(maxWidth: .infinity)
            }
            // Each tab starts its favicon at its own leading edge.
            .environment(\.sidebarRowContentIndent, 0)
        }
    }

    // MARK: - Actions - Layout

    /// The symbol column, as wide as a folder header's.
    private var columnWidth: CGFloat {
        (configuration.capabilities.savedFolderHeaderMetrics.iconWidth + 6)
            * BrowserSidebarDensity(tabScale).contentScale
    }

    /// The column's place: the member favicons' own, past any folders
    /// around the split.
    private var leadingInset: CGFloat {
        configuration.headerLeadingInset + folderIndent
    }

    private var chevronSize: CGFloat {
        configuration.metrics.headerGlyphSize * 0.75 * BrowserSidebarDensity(tabScale).contentScale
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
