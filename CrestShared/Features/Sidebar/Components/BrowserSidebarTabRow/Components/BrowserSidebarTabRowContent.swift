import SwiftUI

/// What a sidebar tab row draws inside its surface: the tab, the control that
/// offers its page to the Space's running share while it may, and the one
/// control that puts it away.
struct BrowserSidebarTabRowContent: View {
    // MARK: - Variables

    let configuration: BrowserSidebarTabRowConfiguration
    let interaction: BrowserSidebarTabRowInteractionContext

    @Environment(\.sidebarRowContentIndent) private var folderIndent

    // MARK: - Actions - Drawing

    var body: some View {
        rowContent
            .modifier(
                BrowserSidebarTabTrailingControl(
                    configuration: configuration,
                    isHovering: interaction.isHovering,
                    isRenaming: interaction.isRenaming
                )
            )
            .padding(.trailing, configuration.metrics.contentTrailingInset)
    }

    /// The tab, and the control that offers its page to the Space's running
    /// share while it may. The trailing control reserves its own width around
    /// this, so revealing the offer never moves the pointer or reflows the row
    /// it is offered on.
    @ViewBuilder
    private var rowContent: some View {
        if configuration.tabSharingOffersThisTab {
            HStack(spacing: configuration.metrics.contentSpacing) {
                leadingContent
                BrowserSidebarTabShareControl(
                    configuration: configuration,
                    isHovering: interaction.isHovering
                )
            }
        } else {
            leadingContent
        }
    }

    @ViewBuilder
    private var leadingContent: some View {
        if interaction.isRenaming {
            BrowserSidebarTabRenameField(
                tab: configuration.tab,
                favicons: configuration.favicons,
                profileID: configuration.profileID,
                metrics: configuration.metrics,
                leadingInset: configuration.metrics.contentLeadingInset + folderIndent,
                draftTitle: interaction.draftTitle,
                commitTitle: interaction.commitTitle,
                cancelTitleEditing: interaction.cancelTitleEditing
            )
        } else {
            BrowserSidebarTabActivationButton(
                tab: configuration.tab,
                favicons: configuration.favicons,
                profileID: configuration.profileID,
                isSelected: configuration.isSelected,
                isLoaded: configuration.isLoaded,
                metrics: configuration.metrics,
                leadingInset: configuration.metrics.contentLeadingInset + folderIndent,
                restoreSavedLocation: configuration.restoreSavedLocation,
                iconCustomization: BrowserIconCustomizationPresentation(
                    isPresented: interaction.isChoosingIcon,
                    title: "Tab Icon",
                    currentEmoji: configuration.tab.emojiIcon,
                    // Reset applies to explicit icon overrides.
                    showsReset: !configuration.tab.iconMode.followsPage,
                    resetTitle: "Use Website Icon",
                    setEmoji: interaction.setEmojiIcon,
                    reset: interaction.resetIcon
                ),
                select: interaction.activate
            )
            .modifier(
                BrowserTabSelectionAccessibility(
                    tabID: configuration.tab.id, spaceID: configuration.spaceID, browser: configuration.browser,
                    isActive: configuration.isSelected, isLoaded: configuration.isLoaded))
        }
    }
}
