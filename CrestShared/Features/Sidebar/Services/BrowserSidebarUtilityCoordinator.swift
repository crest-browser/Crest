import Foundation

/// Routes sidebar actions through the window that owns the displayed Space.
@MainActor
struct BrowserSidebarUtilityCoordinator {
    let browser: BrowserStore
    let downloadCenter: BrowserDownloadCenter
    let spaceAccess: BrowserSpaceAccessController
    var actions: BrowserUtilityListActions {
        BrowserUtilityListActions(
            restoreArchivedTab: browser.reopenArchivedTab,
            openDownload: openDownload,
            performDownloadAction: performDownloadAction
        )
    }

    /// Has the core send the finished file of the download `downloadID` to
    /// `destination`, unless the Space may not show it.
    private func openDownload(
        _ downloadID: UUID, in destination: DownloadDestination, matching assignment: BrowserSpaceRuntimeAssignment
    ) {
        guard browser.selectedUnlockedSpace(matching: assignment, accessController: spaceAccess) != nil else { return }
        let choice = DownloadDestinationChoice(
            workspaceID: browser.family.workspaceID, spaceID: assignment.spaceID, downloadID: downloadID,
            destination: destination)
        browser.choose(.downloadDestinationChoice(choice), matching: assignment)
    }

    /// Has the core carry `action` out on the download `downloadID`, unless
    /// the Space may not show it or its row no longer offers the action.
    private func performDownloadAction(
        _ downloadID: UUID, _ action: DownloadRowAction, matching assignment: BrowserSpaceRuntimeAssignment
    ) {
        guard browser.selectedUnlockedSpace(matching: assignment, accessController: spaceAccess) != nil else { return }
        let choice = DownloadMenuChoice(
            workspaceID: browser.family.workspaceID, spaceID: assignment.spaceID, downloadID: downloadID,
            action: action)
        downloadCenter.send(
            ChooseMenuEntry(
                choice: .downloadMenuChoice(choice),
                context: CommandContext(
                    windowID: browser.windowID, layoutDirection: .leftToRight, fromKeys: false), surface: nil))
    }
}
