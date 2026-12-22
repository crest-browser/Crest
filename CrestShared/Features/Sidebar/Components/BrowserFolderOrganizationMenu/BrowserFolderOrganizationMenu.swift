import SwiftUI

/// What a folder or group offers, the same from its context menu, from the
/// `…` button at its header's trailing edge and from its chip in a tab strip.
struct BrowserFolderOrganizationMenu: View {

    let folder: FolderStateModel
    let context: BrowserSidebarListContext
    let assignment: BrowserFolderRuntimeAssignment
    let createNestedFolder: () -> Void
    let renameFolder: () -> Void
    let changeColor: () -> Void
    let changeIcon: () -> Void
    let deleteFolder: () -> Void

    @Environment(\.browserInteractionCapabilities) private var capabilities

    init(
        folder: FolderStateModel, context: BrowserSidebarListContext, assignment: BrowserFolderRuntimeAssignment,
        createNestedFolder: @escaping () -> Void, renameFolder: @escaping () -> Void,
        changeColor: @escaping () -> Void, changeIcon: @escaping () -> Void, deleteFolder: @escaping () -> Void
    ) {
        self.folder = folder
        self.context = context
        self.assignment = assignment
        self.createNestedFolder = createNestedFolder
        self.renameFolder = renameFolder
        self.changeColor = changeColor
        self.changeIcon = changeIcon
        self.deleteFolder = deleteFolder
    }

    /// The menu of the folder `configuration` draws, raising its presentations
    /// through `interaction`.
    init(configuration: BrowserFolderGroupConfiguration, interaction: BrowserFolderGroupInteractionContext) {
        self.init(
            folder: configuration.folder, context: configuration.context,
            assignment: configuration.folderRuntimeAssignment,
            createNestedFolder: interaction.beginCreatingChild,
            renameFolder: interaction.beginRenaming,
            changeColor: { interaction.isChoosingColor.wrappedValue = true },
            changeIcon: { interaction.isChoosingIcon.wrappedValue = true },
            deleteFolder: Self.deleting(
                configuration.folder, in: configuration.browser, matching: configuration.folderRuntimeAssignment,
                confirm: { interaction.isConfirmingDeletion.wrappedValue = true }))
    }

    /// The menu of `folder` outside the sidebar's list, as its chip in a tab
    /// strip offers it, `confirm` asking before a delete that takes what it
    /// holds along.
    init(
        folder: FolderStateModel, context: BrowserSidebarListContext, assignment: BrowserFolderRuntimeAssignment,
        createNestedFolder: @escaping () -> Void, renameFolder: @escaping () -> Void,
        changeColor: @escaping () -> Void, changeIcon: @escaping () -> Void,
        confirmDeletion confirm: @escaping () -> Void
    ) {
        self.init(
            folder: folder, context: context, assignment: assignment, createNestedFolder: createNestedFolder,
            renameFolder: renameFolder, changeColor: changeColor, changeIcon: changeIcon,
            deleteFolder: Self.deleting(folder, in: context.browser, matching: assignment, confirm: confirm))
    }

    /// Deleting `folder`: a folder that takes what it holds along asks first
    /// through `confirm`; a group's tabs stay where they are, so it goes at
    /// once.
    private static func deleting(
        _ folder: FolderStateModel, in browser: BrowserStore, matching assignment: BrowserFolderRuntimeAssignment,
        confirm: @escaping () -> Void
    ) -> () -> Void {
        {
            if folder.kind.asksBeforeDeleting {
                confirm()
            } else {
                browser.deleteFolder(folder.id, matching: assignment.spaceAssignment)
            }
        }
    }

    var body: some View {
        Group {
            if capabilities.allowsMultiSelection,
                let request = BrowserSidebarSelection.capture(for: .folder(folder.id), in: context.browser)
            {
                BrowserTabBatchMenu(request: request, browser: context.browser, spaceAccess: context.spaceAccess)
            } else {
                BrowserFolderOrganizationMenuContent(menu: self)
                BrowserSidebarSelectionMenu(
                    item: .folder(folder.id), browser: context.browser, spaceID: assignment.spaceID, placement: nil)
            }
        }
        .crestMenuActionLabelStyle()
    }
}
