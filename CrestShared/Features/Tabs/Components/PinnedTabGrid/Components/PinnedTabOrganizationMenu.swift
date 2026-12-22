import SwiftUI

struct PinnedTabOrganizationMenu: View {
    let tab: TabStateModel
    let context: BrowserSidebarListContext
    let assignment: BrowserTabRuntimeAssignment
    let dragState: BrowserTabDragState?
    let renameTab: () -> Void
    let changeIcon: () -> Void

    var body: some View {
        BrowserSidebarMenu(
            subject: .tab(tab.id), context: context,
            assignment: BrowserSpaceRuntimeAssignment(spaceID: assignment.spaceID, profileID: assignment.profileID),
            editing: BrowserSidebarMenuEditing(rename: renameTab, changeIcon: changeIcon)
        )
        .onAppear { dragState?.contextMenuDidOpen(for: assignment) }
        .onDisappear { dragState?.contextMenuDidClose(for: assignment) }
    }
}
