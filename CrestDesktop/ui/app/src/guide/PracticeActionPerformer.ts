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
        super(clipboard, null);
        this.sidebar = sidebar;
    }

    // #endregion

    // #region Actions - Sidebar

    public clearSidebarSelection(action: Actions.ClearSidebarSelection): void {
        this.sidebar.clearSelection(action.spaceId, action.expectedRevision);
    }

    public reselectSidebarItems(action: Actions.ReselectSidebarItems): void {
        this.sidebar.reselect(action.spaceId, action.tabIds, action.folderIds, action.expectedRevision);
    }

    // #endregion

    // #region Actions - Notices

    public override showRejectionNotice(action: Actions.ShowRejectionNotice): void {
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

    public override showSiteDataNotice(_action: Actions.ShowSiteDataNotice): void {}

    public beginDownloadShare(_action: Actions.BeginDownloadShare): void {}

    // #endregion

    // #region Actions - Never Offered

    public override openNextExtension(action: Actions.OpenNextExtension): void {
        this.neverOffered(action);
    }

    public override toggleReaderMode(action: Actions.ToggleReaderMode): void {
        this.neverOffered(action);
    }

    protected override neverOffered(action: Actions.PlatformAction): never {
        throw new Error(
            `The core never offers ${action.$kind} on Windows, yet asked the practice window to perform it.`,
        );
    }

    // #endregion
}
