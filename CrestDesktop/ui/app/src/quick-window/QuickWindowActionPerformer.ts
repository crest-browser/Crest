import type * as Actions from "@crest/contracts";
import {
    type InspectorPanel,
    messageOfRejection,
    type PlatformActionPerformer,
    RefreshPageIcon,
} from "@crest/contracts";

import { Downloads } from "../Downloads.svelte";
import { AuxiliaryWindowActions } from "../shell/AuxiliaryWindowActions";
import { DeveloperTools } from "../shell/DeveloperTools/DeveloperTools";
import { HostWindow } from "../shell/HostWindow";
import { PageDocuments } from "../shell/PageDocuments";
import { WindowClipboard } from "../WindowClipboard";
import { WindowNotices } from "../WindowNotices";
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
    // #region Static Variables

    /** What the person is told of a refused action whose rule says nothing of its own. */
    private static readonly unexplained = "Crest couldn’t complete that. Try again.";

    // #endregion

    // #region Variables

    private readonly window: QuickWindowModel;
    private readonly documents: PageDocuments;

    // #endregion

    // #region Constructors

    public constructor(window: QuickWindowModel) {
        super(new WindowClipboard(window.shell));
        this.window = window;
        this.documents = new PageDocuments(window.session);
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
        this.window.openBeside(action.spaceId);
    }

    /** Open In's Spaces are the Peek's, as the Mac's Quick Window shares its `BrowserPeekDestinationControl`. */
    public promotePeekToSpace(action: Actions.PromotePeekToSpace): void {
        void this.window.keep(action.spaceId);
    }

    // #endregion

    // #region Actions - Page

    public applyPageZoom(action: Actions.ApplyPageZoom): void {
        this.window.zoom.apply(action.pageId, action.factor, action.percent);
    }

    public refreshHostPageIcon(action: Actions.RefreshHostPageIcon): void {
        void this.window.session.core.request(RefreshPageIcon({ pageId: action.pageId })).catch(() => undefined);
    }

    public reloadHostPage(action: Actions.ReloadHostPage): void {
        void this.window.browsing.reload(action.pageId);
    }

    public reloadHostPageFromOrigin(action: Actions.ReloadHostPageFromOrigin): void {
        void this.window.browsing.reload(action.pageId, true);
    }

    public showWebInspector(action: Actions.ShowWebInspector): void {
        this.inspect(action.pageId, null);
    }

    public showWebInspectorPanel(action: Actions.ShowWebInspectorPanel): void {
        this.inspect(action.pageId, action.panel);
    }

    public stopHostPage(action: Actions.StopHostPage): void {
        void this.window.browsing.stop(action.pageId);
    }

    /** Saves the window's page as a PDF, as the Mac's Quick Window does with the page in front. */
    public exportPageAsPdf(action: Actions.ExportPageAsPdf): void {
        this.documents.exportAsPdf(action.pageId);
    }

    public savePageAsWebArchive(action: Actions.SavePageAsWebArchive): void {
        this.documents.saveAsWebArchive(action.pageId);
    }

    public printHostPage(action: Actions.PrintHostPage): void {
        this.documents.print(action.pageId);
    }

    public shareHostPage(action: Actions.ShareHostPage): void {
        this.documents.share(action.pageId, action.link);
    }

    private inspect(pageId: string, panel: InspectorPanel | null): void {
        DeveloperTools.of(this.window.session).inspect(pageId, panel);
    }

    // #endregion

    // #region Actions - Developer Tools

    public toggleDeveloperToolbar(action: Actions.ToggleDeveloperToolbar): void {
        DeveloperTools.of(this.window.session).toggle(action.pageId);
    }

    public selectDeveloperViewport(action: Actions.SelectDeveloperViewport): void {
        DeveloperTools.of(this.window.session).selectViewport(action);
    }

    public copyFullPageCapture(action: Actions.CopyFullPageCapture): void {
        void DeveloperTools.of(this.window.session).copyFullPage(action.pageId);
    }

    public savePortraitCapture(action: Actions.SavePortraitCapture): void {
        void DeveloperTools.of(this.window.session).savePortrait(action);
    }

    public togglePageCapture(action: Actions.TogglePageCapture): void {
        DeveloperTools.of(this.window.session).toggleCapture(action.pageId);
    }

    // #endregion

    // #region Actions - Downloads, Extensions and Reading

    public beginDownloadShare(action: Actions.BeginDownloadShare): void {
        new Downloads(this.window.session).shareFile(action.downloadId);
    }

    public openNextExtension(_action: Actions.OpenNextExtension): void {
        this.window.extensionPopups.openNext();
    }

    public toggleReaderMode(action: Actions.ToggleReaderMode): void {
        this.window.reader.toggle(action.pageId);
    }

    // #endregion

    // #region Actions - Notices

    public showRejectionNotice(action: Actions.ShowRejectionNotice): void {
        WindowNotices.shared.postFailure(
            messageOfRejection(action.rejection) ?? QuickWindowActionPerformer.unexplained,
        );
    }

    public showSiteDataNotice(action: Actions.ShowSiteDataNotice): void {
        WindowNotices.shared.postSiteData(action.category, action.cleared);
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
