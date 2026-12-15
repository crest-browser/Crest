import SwiftUI

/// The row or tile still restores one tab on tap. Its menu can bring
/// back the other tabs that the same incoming sync closed in this Space.
struct BrowserArchiveRestoreMenu: ViewModifier {
    let item: BrowserUtilityListItem
    let assignment: BrowserSpaceRuntimeAssignment
    let actions: BrowserUtilityListActions

    func body(content: Content) -> some View {
        if case .archive(_, let restore?) = item {
            content.contextMenu {
                Button(
                    String(localized: "Restore All \(restore.count) Tabs from This Sync"),
                    systemImage: "arrow.uturn.backward"
                ) {
                    actions.restoreSyncedTabs(restore, assignment)
                }
                .crestMenuActionLabelStyle()
            }
        } else {
            content
        }
    }
}
