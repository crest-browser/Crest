import SwiftUI

/// The menu for the group as a whole: the two ways a split ends.
///
/// Everything that belongs to one pane rather than to the run — moving a member
/// along the carousel, taking it out of the split, and every ordinary tab
/// action beside them — is on the member row's own menu, so there is one place
/// that owns tab organization and one that owns the group.
struct BrowserSidebarSplitGroupContextMenu: View {
    // MARK: - Variables

    let configuration: BrowserSidebarSplitGroupRowConfiguration
    /// Edit the split's name, icon and color where it stands.
    let beginRenaming: () -> Void
    let beginChangingIcon: () -> Void
    let beginChangingTint: () -> Void

    // MARK: - Initializers

    /// The menu of the split `configuration` draws, editing it in place
    /// through `interaction`.
    init(
        configuration: BrowserSidebarSplitGroupRowConfiguration,
        interaction: BrowserSidebarSplitGroupRowInteractionContext
    ) {
        self.configuration = configuration
        beginRenaming = interaction.beginRenaming
        beginChangingIcon = interaction.beginChangingIcon
        beginChangingTint = interaction.beginChangingTint
    }

    /// The menu of the split `configuration` stands for outside the
    /// sidebar's list, as its chip in a tab strip offers it.
    init(
        configuration: BrowserSidebarSplitGroupRowConfiguration, beginRenaming: @escaping () -> Void,
        beginChangingIcon: @escaping () -> Void, beginChangingTint: @escaping () -> Void
    ) {
        self.configuration = configuration
        self.beginRenaming = beginRenaming
        self.beginChangingIcon = beginChangingIcon
        self.beginChangingTint = beginChangingTint
    }

    // MARK: - Actions - Presentation

    var body: some View {
        Group {
            if let first = configuration.members.first,
                let request = BrowserSidebarSelection.capture(for: .tab(first.id), in: configuration.browser)
            {
                BrowserTabBatchMenu(
                    request: request, browser: configuration.browser,
                    spaceAccess: configuration.spaceAccess, pageAccess: configuration.context.pageAccess)
            } else {
                Button("Rename Split View…", systemImage: "pencil", action: beginRenaming)
                    .disabled(!configuration.isAvailableForDisplay)

                Button("Change Icon…", systemImage: "face.smiling", action: beginChangingIcon)
                    .disabled(!configuration.isAvailableForDisplay)

                Button("Change Color…", systemImage: "paintpalette", action: beginChangingTint)
                    .disabled(!configuration.isAvailableForDisplay)

                Divider()

                Button("Separate All Tabs", systemImage: "rectangle.split.2x1.slash") {
                    guard configuration.isCurrentAndUnlocked,
                        let first = configuration.members.first
                    else { return }
                    configuration.browser.dissolveSplit(
                        containing: first.id,
                        matching: configuration.assignment
                    )
                }
                .disabled(!configuration.isAvailableForDisplay)

                if configuration.canClose {
                    Divider()

                    Button("Close Split", systemImage: "xmark", role: .destructive, action: configuration.closeSplit)
                        .disabled(!configuration.isAvailableForDisplay)
                }
            }
        }
        .crestMenuActionLabelStyle()
    }
}
