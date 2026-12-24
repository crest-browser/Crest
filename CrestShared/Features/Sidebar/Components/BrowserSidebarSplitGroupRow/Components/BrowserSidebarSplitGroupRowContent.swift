import SwiftUI

/// The split as the sidebar shows it: in a pointer sidebar one row of its
/// tabs side by side until the person opens it, and otherwise its tab rows
/// under the group's header, their icons and titles one folder step past the
/// header's as a folder's tabs are. Each member can be dragged out. A split
/// being renamed shows its header for the name, whichever it shows.
struct BrowserSidebarSplitGroupRowContent: View {
    let configuration: BrowserSidebarSplitGroupRowConfiguration
    let interaction: BrowserSidebarSplitGroupRowInteractionContext

    @Environment(\.sidebarLayerDepth) private var depth
    @Environment(\.sidebarRowContentIndent) private var folderIndent

    var body: some View {
        Group {
            if configuration.showsOneRow, !interaction.isRenaming {
                BrowserSidebarSplitGroupLine(configuration: configuration, interaction: interaction)
            } else {
                list
            }
        }
        .environment(\.sidebarLayerDepth, depth + 1)
        // The folder surface around the split pads its top and bottom.
        .padding(.horizontal, BrowserSidebarMetrics.containerPadding)
    }

    /// The header with the split's tabs listed under it.
    private var list: some View {
        VStack(spacing: configuration.metrics.memberSpacing) {
            BrowserSidebarSplitGroupHeader(
                configuration: configuration,
                interaction: interaction
            )

            // Each member keeps its own identity: selecting one prepositions
            // the sidebar's scroll onto the row the page will zoom from, and a
            // group whose rows shared one identity would scroll to the wrong
            // place — or to nowhere at all.
            ForEach(configuration.shownMembers, id: \.id) { member in
                BrowserSidebarTabRow(tab: member, context: configuration.context, isSplitGroupMember: true)
                    .equatable()
                    .id(BrowserSidebarReorderItemID.tab(member.id))
            }
            .environment(\.sidebarRowContentIndent, folderIndent + BrowserFolderLayout.contentIndent)
        }
    }
}
