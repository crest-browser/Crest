import SwiftUI

/// The group's own row, standing as a folder's header does: the stacked
/// icons in the folder symbol's column, a chevron in their place while the
/// split is closed or, in a pointer sidebar, under the pointer, the title in
/// a folder title's font, and the same height. A click closes the split, back
/// into one row in a pointer sidebar and under its header in a touch one,
/// or opens it, and a double click renames it.
///
/// It is also the only part of the split that belongs to the group rather
/// than to one of its tabs, so it carries the group's drag and its menu,
/// which holds "Separate All Tabs", behind the trailing ellipsis too.
struct BrowserSidebarSplitGroupHeader: View {
    let configuration: BrowserSidebarSplitGroupRowConfiguration
    let interaction: BrowserSidebarSplitGroupRowInteractionContext

    @Environment(\.sidebarRowContentIndent) private var folderIndent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var tabScale: Double { BrowserDeviceAppearanceStore.shared.tabScale }

    var body: some View {
        HStack(spacing: BrowserFolderLayout.headerSpacing) {
            if interaction.isRenaming {
                HStack(spacing: BrowserFolderLayout.headerSpacing) {
                    icon
                    TextField("Split View Name", text: interaction.draftTitle)
                        .textFieldStyle(.plain)
                        .browserSidebarRenameFocus(commit: interaction.commitTitle)
                        .submitLabel(.done)
                        .onSubmit(interaction.commitTitle)
                        .onKeyPress(.escape) {
                            interaction.cancelTitleEditing()
                            return .handled
                        }
                        .accessibilityIdentifier("split-group-rename-field")
                    Spacer(minLength: CrestSpacing.small)
                }
            } else {
                Button(action: toggleCollapse) {
                    HStack(spacing: BrowserFolderLayout.headerSpacing) {
                        icon
                        BrowserSidebarSplitGroupTitle(configuration: configuration)
                        Spacer(minLength: CrestSpacing.small)
                    }
                    .frame(maxHeight: .infinity)
                    // A finger gets the split's padding too, as a folder's
                    // header does.
                    .contentShape(
                        Rectangle().inset(
                            by: configuration.capabilities.supportsTouch ? -BrowserFolderLayout.headerTouchReach : 0))
                }
                .buttonStyle(.crestDisclosure)
                #if os(macOS)
                    .simultaneousGesture(TapGesture(count: 2).onEnded(interaction.beginRenaming))
                #endif
                .modifier(
                    BrowserPlatformRowAuxiliaryClickModifier(
                        perform: configuration.canClose ? interaction.closeSplit : nil
                    )
                )
                .accessibilityLabel(configuration.shownTitle)
                .accessibilityValue(BrowserChromeAccessibility.folderValue(isExpanded: !configuration.isClosed))
                .accessibilityHint(configuration.isClosed ? "Expands this Split View" : "Collapses this Split View")
                .accessibilityAddTraits(configuration.isPresented ? .isSelected : [])
            }
            actionsMenu
        }
        .browserFolderHeaderLayout(metrics: headerMetrics, leadingInset: leadingInset)
        // The header stands at its own height. Where that height is only a
        // floor, as on a touch screen, the label that fills it would take
        // all the room the list offers, such as the rest of a short list's
        // screen.
        .fixedSize(horizontal: false, vertical: true)
        .modifier(
            BrowserSidebarDensityFont(scale: tabScale, supportsTouch: configuration.capabilities.supportsTouch)
        )
        // The separation a tab row keeps, as a folder's header does.
        .padding(
            .vertical,
            BrowserSidebarDensity.current.rowSeparation(
                hasBorders: BrowserDeviceAppearanceStore.shared.tabs.borders.bordersEveryTab) / 2
        )
        .contentShape(.rect)
        .browserSplitGroupDraggable(
            item: configuration.dragItem,
            members: configuration.members,
            favicons: configuration.context.favicons,
            placement: configuration.placement,
            folderID: configuration.folderID,
            reorder: configuration.reorderContext,
            isEnabled: configuration.isAvailableForDisplay && configuration.capabilities.supportsOrganization
                && !interaction.isRenaming,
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
    }

    private var headerMetrics: BrowserFolderHeaderMetrics {
        configuration.capabilities.savedFolderHeaderMetrics
    }

    /// The icons' column: the member favicons' own, past any folders around
    /// the split.
    private var leadingInset: CGFloat {
        configuration.headerLeadingInset + folderIndent
    }

    /// The symbol column: the stacked icons, or a chevron in their place,
    /// turning as the Space header's does.
    private var icon: some View {
        BrowserSidebarSplitGroupDisclosure(configuration: configuration, glyphSize: chevronSize)
            .frame(width: (headerMetrics.iconWidth + 6) * BrowserSidebarDensity(tabScale).contentScale)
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

    /// The split's chevron, sized to sit in the column the stacked icons
    /// fill.
    private var chevronSize: CGFloat {
        configuration.metrics.headerGlyphSize * 0.75 * BrowserSidebarDensity(tabScale).contentScale
    }

    /// The group's actions, the same ones its context menu holds.
    private var actionsMenu: some View {
        Menu {
            BrowserSidebarSplitGroupContextMenu(configuration: configuration, interaction: interaction)
        } label: {
            Image(systemName: "ellipsis")
                .frame(width: headerMetrics.iconWidth, height: headerMetrics.iconWidth)
                .contentShape(.rect)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .crestMenuActionLabelStyle()
        .tint(.primary)
        .fixedSize()
        .accessibilityLabel("Split View actions")
        .disabled(!configuration.isAvailableForDisplay)
    }

    /// Opens or closes the split's tabs with a folder's own motion, unless
    /// the click ended a drag.
    private func toggleCollapse() {
        guard !configuration.sidebarInteraction.sidebarReorderState.suppressesActivation else { return }
        withAnimation(CrestMotion.disclosure.unlessReducingMotion(reduceMotion)) {
            interaction.toggleCollapse()
        }
    }
}

/// The split's title as a folder's reads: in the split's color where the
/// person tints folder titles, and bold while the split holds the shown tab
/// where every folder stays visible.
private struct BrowserSidebarSplitGroupTitle: View {
    let configuration: BrowserSidebarSplitGroupRowConfiguration

    @Environment(\.colorScheme) private var colorScheme
    private var tintsTitle: Bool { BrowserDeviceAppearanceStore.shared.foldersTintTitle }
    private var alwaysVisible: Bool { BrowserDeviceAppearanceStore.shared.foldersAlwaysVisible }

    var body: some View {
        Text(configuration.shownTitle)
            .foregroundStyle(
                tintsTitle
                    ? (configuration.tint ?? .folderDefault).folderTitleColor(onDarkBackground: colorScheme == .dark)
                        .color
                    : .primary
            )
            .fontWeight(tintsTitle || (alwaysVisible && configuration.isPresented) ? .semibold : .regular)
            .lineLimit(1)
    }
}
