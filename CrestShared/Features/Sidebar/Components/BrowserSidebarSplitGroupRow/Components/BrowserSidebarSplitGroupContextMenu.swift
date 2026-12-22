import SwiftUI

/// The menu for the group as a whole: the two ways a split ends.
///
/// Everything that belongs to one pane rather than to the run — moving a member
/// along the carousel, taking it out of the split, and every ordinary tab
/// action beside them — is on the member row's own menu, so there is one place
/// that owns tab organization and one that owns the group. Where it is shown
/// with none of the sidebar's editing in place, as a split's stacked icons
/// across a bar are, it leaves out what edits the row: its name, icon and
/// color.
struct BrowserSidebarSplitGroupContextMenu: View {
    // MARK: - Variables

    let configuration: BrowserSidebarSplitGroupRowConfiguration
    /// Edit the split's name, icon and color in place, or nil where the
    /// split offers no such editing.
    let beginRenaming: (() -> Void)?
    let beginChangingIcon: (() -> Void)?
    let beginChangingTint: (() -> Void)?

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

    /// The menu of the split `configuration` draws, with no editing in place.
    init(configuration: BrowserSidebarSplitGroupRowConfiguration) {
        self.configuration = configuration
        beginRenaming = nil
        beginChangingIcon = nil
        beginChangingTint = nil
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
                if let beginRenaming {
                    Button("Rename Split View…", systemImage: "pencil", action: beginRenaming)
                        .disabled(!configuration.isAvailableForDisplay)
                }

                if let beginChangingIcon {
                    Button("Change Icon…", systemImage: "face.smiling", action: beginChangingIcon)
                        .disabled(!configuration.isAvailableForDisplay)
                }

                if let beginChangingTint {
                    Button("Change Color…", systemImage: "paintpalette", action: beginChangingTint)
                        .disabled(!configuration.isAvailableForDisplay)
                }

                if beginRenaming != nil || beginChangingIcon != nil || beginChangingTint != nil {
                    Divider()
                }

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
