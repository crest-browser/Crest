import type * as Actions from "@crest/contracts";
import { GuideLabel, messageOfRejection, type PlatformActionPerformer } from "@crest/contracts";

import { AuxiliaryWindowActions } from "../shell/AuxiliaryWindowActions";
import type { WindowSidebar } from "../shell/Sidebar/WindowSidebar.svelte";
import type { WindowClipboard } from "../WindowClipboard";
import { WindowNotices } from "../WindowNotices";

/**
 * Performs what the core asks of Getting Started's practice window, as the
 * window's own performer (`WindowActionPerformer`) does for a browser window:
 * the practice window is a sidebar over pretend pages, so its sidebar renames,
 * picks looks, asks before deleting and keeps its selection as the window's
 * does, and a copy or a refusal reaches the clipboard and the notices as in
 * any window. It has no live pages or other windows of its own.
 */
export class PracticeActionPerformer extends AuxiliaryWindowActions implements PlatformActionPerformer {
    // #region Variables

    private readonly sidebar: WindowSidebar;

    // #endregion

    // #region Constructors

    public constructor(sidebar: WindowSidebar, clipboard: WindowClipboard) {
        super(clipboard);
        this.sidebar = sidebar;
    }

    // #endregion

    // #region Actions - Sidebar

    public addFolderToSidebarSelection(action: Actions.AddFolderToSidebarSelection): void {
        this.sidebar.addFolderToSelection(action.spaceId, action.folderId);
    }

    public addTabToSidebarSelection(action: Actions.AddTabToSidebarSelection): void {
        this.sidebar.addTabToSelection(action.spaceId, action.tabId);
    }

    public beginFolderRename(action: Actions.BeginFolderRename): void {
        this.sidebar.renameFolder(action.spaceId, action.folderId);
    }

    public beginSplitGroupRename(action: Actions.BeginSplitGroupRename): void {
        this.sidebar.renameSplitGroup(action.spaceId, action.groupId);
    }

    public beginTabRename(action: Actions.BeginTabRename): void {
        this.sidebar.renameTab(action.spaceId, action.tabId);
    }

    public clearSidebarSelection(action: Actions.ClearSidebarSelection): void {
        this.sidebar.clearSelection(action.spaceId, action.expectedRevision);
    }

    public confirmDeleteFolder(action: Actions.ConfirmDeleteFolder): void {
        this.sidebar.confirmDeleteFolder(action.spaceId, action.folderId);
    }

    public pickFolderColor(action: Actions.PickFolderColor): void {
        this.sidebar.chooseFolderLook(action.spaceId, action.folderId, true);
    }

    public pickFolderIcon(action: Actions.PickFolderIcon): void {
        this.sidebar.chooseFolderLook(action.spaceId, action.folderId, false);
    }

    public pickSplitGroupColor(action: Actions.PickSplitGroupColor): void {
        this.sidebar.chooseSplitLook(action.spaceId, action.groupId, true);
    }

    public pickSplitGroupIcon(action: Actions.PickSplitGroupIcon): void {
        this.sidebar.chooseSplitLook(action.spaceId, action.groupId, false);
    }

    public pickTabIcon(action: Actions.PickTabIcon): void {
        this.sidebar.chooseTabIcon(action.spaceId, action.tabId);
    }

    public reselectSidebarItems(action: Actions.ReselectSidebarItems): void {
        this.sidebar.reselect(action.spaceId, action.tabIds, action.folderIds, action.expectedRevision);
    }

    public selectAllSidebarItems(action: Actions.SelectAllSidebarItems): void {
        this.sidebar.selectAll(action.spaceId, action.sections);
    }

    // #endregion

    // #region Actions - Notices

    public showRejectionNotice(action: Actions.ShowRejectionNotice): void {
        WindowNotices.shared.postFailure(messageOfRejection(action.rejection) ?? GuideLabel.unexplainedFailure.text);
    }

    // #endregion

    // #region Actions - The Host Owns the Windows

    public closeHostWindow(_action: Actions.CloseHostWindow): void {}

    public openBlankWindow(_action: Actions.OpenBlankWindow): void {}

    public openNormalWindow(_action: Actions.OpenNormalWindow): void {}

    public openPrivateWindow(_action: Actions.OpenPrivateWindow): void {}

    public openQuickWindow(_action: Actions.OpenQuickWindow): void {}

    public openLocationPalette(_action: Actions.OpenLocationPalette): void {}

    public promotePeekToSpace(_action: Actions.PromotePeekToSpace): void {}

    // #endregion

    // #region Actions - No Live Pages

    public applyPageZoom(_action: Actions.ApplyPageZoom): void {}

    public refreshHostPageIcon(_action: Actions.RefreshHostPageIcon): void {}

    public reloadHostPage(_action: Actions.ReloadHostPage): void {}

    public reloadHostPageFromOrigin(_action: Actions.ReloadHostPageFromOrigin): void {}

    public stopHostPage(_action: Actions.StopHostPage): void {}

    public showSiteDataNotice(_action: Actions.ShowSiteDataNotice): void {}

    public exportPageAsPdf(_action: Actions.ExportPageAsPdf): void {}

    public printHostPage(_action: Actions.PrintHostPage): void {}

    public savePageAsWebArchive(_action: Actions.SavePageAsWebArchive): void {}

    public shareHostPage(_action: Actions.ShareHostPage): void {}

    public beginDownloadShare(_action: Actions.BeginDownloadShare): void {}

    public showWebInspector(_action: Actions.ShowWebInspector): void {}

    public showWebInspectorPanel(_action: Actions.ShowWebInspectorPanel): void {}

    public toggleDeveloperToolbar(_action: Actions.ToggleDeveloperToolbar): void {}

    public selectDeveloperViewport(_action: Actions.SelectDeveloperViewport): void {}

    public copyFullPageCapture(_action: Actions.CopyFullPageCapture): void {}

    public savePortraitCapture(_action: Actions.SavePortraitCapture): void {}

    public togglePageCapture(_action: Actions.TogglePageCapture): void {}

    // #endregion

    // #region Actions - Never Offered

    public openNextExtension(action: Actions.OpenNextExtension): void {
        this.neverOffered(action);
    }

    public toggleReaderMode(action: Actions.ToggleReaderMode): void {
        this.neverOffered(action);
    }

    protected override neverOffered(action: Actions.PlatformAction): never {
        throw new Error(
            `The core never offers ${action.$kind} on Windows, yet asked the practice window to perform it.`,
        );
    }

    // #endregion
}
