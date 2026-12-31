import type * as Actions from "@crest/contracts";
import type { PlatformActionPerformer } from "@crest/contracts";

import { Downloads } from "../Downloads.svelte";
import { AuxiliaryWindowActions } from "../shell/AuxiliaryWindowActions";
import { HostWindow } from "../shell/HostWindow";
import { WindowClipboard } from "../WindowClipboard";
import type { QuickWindowModel } from "./QuickWindowModel.svelte";

/**
 * Performs what the core asks of a Quick Window (`PlatformAction`), as a
 * browser window's `WindowActionPerformer` does: the commands the window runs
 * for its own page, under the identity the shell gives it, come back here.
 * It opens windows, edits its address, keeps its page in a Space, reloads,
 * zooms, inspects, prints and saves its page, copies, and tells of refusals.
 * It has no sidebar. AuxiliaryWindowActions covers what neither it nor
 * the practice window owns.
 */
export class QuickWindowActionPerformer extends AuxiliaryWindowActions implements PlatformActionPerformer {
    // #region Variables

    private readonly window: QuickWindowModel;

    // #endregion

    // #region Constructors

    public constructor(window: QuickWindowModel) {
        super(new WindowClipboard(window.shell), window);
        this.window = window;
    }

    // #endregion

    // #region Actions - Windows

    public closeHostWindow(_action: Actions.CloseHostWindow): void {
        this.window.requestClose();
    }

    /** Open Location edits the window's address, as the Mac's `openLocationInKeyQuickWindow`. */
    public openLocationPalette(_action: Actions.OpenLocationPalette): void {
        this.window.palette.editLocation();
    }

    public openNormalWindow(_action: Actions.OpenNormalWindow): void {
        void this.window.shell.window("new");
    }

    public openBlankWindow(action: Actions.OpenBlankWindow): void {
        new HostWindow(this.window.session).openBlank(action.spaceId);
    }

    public openPrivateWindow(action: Actions.OpenPrivateWindow): void {
        void this.window.shell.openPrivateWindow(action.initialUrl);
    }

    /** Another Quick Window beside this one, as the Mac's `openQuickWindowBesideKeyQuickWindow`. */
    public openQuickWindow(action: Actions.OpenQuickWindow): void {
        void this.window.request
            .beside(action.spaceId ?? this.window.spaceId, action.initialUrl)
            .open(this.window.shell);
    }

    /** Open In's Spaces are the Peek's, as the Mac's Quick Window shares its `BrowserPeekDestinationControl`. */
    public promotePeekToSpace(action: Actions.PromotePeekToSpace): void {
        void this.window.keep(action.spaceId);
    }

    // #endregion

    // #region Actions - Downloads

    public beginDownloadShare(action: Actions.BeginDownloadShare): void {
        new Downloads(this.window.session).shareFile(action.downloadId);
    }

    // #endregion

    // #region Actions - No Sidebar

    public addFolderToSidebarSelection(_action: Actions.AddFolderToSidebarSelection): void {}

    public addTabToSidebarSelection(_action: Actions.AddTabToSidebarSelection): void {}

    public beginFolderRename(_action: Actions.BeginFolderRename): void {}

    public beginSplitGroupRename(_action: Actions.BeginSplitGroupRename): void {}

    public beginTabRename(_action: Actions.BeginTabRename): void {}

    public clearSidebarSelection(_action: Actions.ClearSidebarSelection): void {}

    public confirmDeleteFolder(_action: Actions.ConfirmDeleteFolder): void {}

    public pickFolderColor(_action: Actions.PickFolderColor): void {}

    public pickFolderIcon(_action: Actions.PickFolderIcon): void {}

    public pickSplitGroupColor(_action: Actions.PickSplitGroupColor): void {}

    public pickSplitGroupIcon(_action: Actions.PickSplitGroupIcon): void {}

    public pickTabIcon(_action: Actions.PickTabIcon): void {}

    public reselectSidebarItems(_action: Actions.ReselectSidebarItems): void {}

    public selectAllSidebarItems(_action: Actions.SelectAllSidebarItems): void {}

    // #endregion

    // #region Actions - Unexpected Requests

    protected override neverOffered(action: Actions.PlatformAction): never {
        throw new Error(`The core never offers ${action.$kind} on Windows, yet asked a Quick Window to perform it.`);
    }

    // #endregion
}
