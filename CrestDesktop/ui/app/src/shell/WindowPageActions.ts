import type * as Actions from "@crest/contracts";
import { messageOfRejection, RefreshPageIcon, SetupLabel } from "@crest/contracts";

import type { Browsing } from "../core/Browsing";
import type { Session } from "../Session";
import type { WindowClipboard } from "../WindowClipboard";
import { WindowNotices } from "../WindowNotices";
import { DeveloperTools } from "./DeveloperTools/DeveloperTools";
import type { WindowExtensionPopups } from "./ExtensionActions/WindowExtensionPopups.svelte";
import { PageDocuments } from "./PageDocuments";
import type { PageZoom } from "./PageZoom.svelte";
import type { WindowReaderMode } from "./ReaderMode/WindowReaderMode.svelte";

// #region Types

/** What both a browser window and a Quick Window own for their pages. */
export interface WindowPageParts {
    readonly session: Session;
    readonly browsing: Browsing;
    readonly zoom: PageZoom;
    readonly reader: WindowReaderMode;
    readonly extensionPopups: WindowExtensionPopups;
}

// #endregion

/**
 * Delivers the core’s page actions to the window’s existing services. The
 * practice window supplies only a clipboard because its pages are pretend.
 * Each concrete performer still answers for every platform action.
 */
export abstract class WindowPageActions {
    // #region Variables

    private readonly clipboard: WindowClipboard;
    private readonly browser: WindowPageParts | null;
    private readonly documents: PageDocuments | null;

    private get tools(): DeveloperTools | null {
        return this.browser && DeveloperTools.of(this.browser.session);
    }

    // #endregion

    // #region Constructors

    protected constructor(clipboard: WindowClipboard, browser: WindowPageParts | null) {
        this.clipboard = clipboard;
        this.browser = browser;
        this.documents = browser && new PageDocuments(browser.session);
    }

    // #endregion

    // #region Actions - Clipboard and Notices

    public copyLinkMarkdown(action: Actions.CopyLinkMarkdown): void {
        this.clipboard.copyMarkdown(action.link);
    }

    public copyLinkUrls(action: Actions.CopyLinkUrls): void {
        this.clipboard.copyLinks(action.links);
    }

    public copyPlainText(action: Actions.CopyPlainText): void {
        this.clipboard.copyText(action.text);
    }

    public showRejectionNotice(action: Actions.ShowRejectionNotice): void {
        WindowNotices.shared.postFailure(messageOfRejection(action.rejection) ?? SetupLabel.unexplained.text);
    }

    public showSiteDataNotice(action: Actions.ShowSiteDataNotice): void {
        WindowNotices.shared.postSiteData(action.category, action.cleared);
    }

    // #endregion

    // #region Actions - Browsing

    public reloadHostPage(action: Actions.ReloadHostPage): void {
        void this.browser?.browsing.reload(action.pageId);
    }

    public reloadHostPageFromOrigin(action: Actions.ReloadHostPageFromOrigin): void {
        void this.browser?.browsing.reload(action.pageId, true);
    }

    public stopHostPage(action: Actions.StopHostPage): void {
        void this.browser?.browsing.stop(action.pageId);
    }

    public refreshHostPageIcon(action: Actions.RefreshHostPageIcon): void {
        void this.browser?.session.core.request(RefreshPageIcon({ pageId: action.pageId })).catch(() => undefined);
    }

    public applyPageZoom(action: Actions.ApplyPageZoom): void {
        this.browser?.zoom.apply(action.pageId, action.factor, action.percent);
    }

    public toggleReaderMode(action: Actions.ToggleReaderMode): void {
        this.browser?.reader.toggle(action.pageId);
    }

    public openNextExtension(_action: Actions.OpenNextExtension): void {
        this.browser?.extensionPopups.openNext();
    }

    // #endregion

    // #region Actions - Documents

    public shareHostPage(action: Actions.ShareHostPage): void {
        this.documents?.share(action.pageId, action.link);
    }

    public exportPageAsPdf(action: Actions.ExportPageAsPdf): void {
        this.documents?.exportAsPdf(action.pageId);
    }

    public savePageAsWebArchive(action: Actions.SavePageAsWebArchive): void {
        this.documents?.saveAsWebArchive(action.pageId);
    }

    public printHostPage(action: Actions.PrintHostPage): void {
        this.documents?.print(action.pageId);
    }

    // #endregion

    // #region Actions - Developer Tools

    public showWebInspector(action: Actions.ShowWebInspector): void {
        this.tools?.inspect(action.pageId, null);
    }

    public showWebInspectorPanel(action: Actions.ShowWebInspectorPanel): void {
        this.tools?.inspect(action.pageId, action.panel);
    }

    public toggleDeveloperToolbar(action: Actions.ToggleDeveloperToolbar): void {
        this.tools?.toggle(action.pageId);
    }

    public selectDeveloperViewport(action: Actions.SelectDeveloperViewport): void {
        this.tools?.selectViewport(action);
    }

    public copyFullPageCapture(action: Actions.CopyFullPageCapture): void {
        void this.tools?.copyFullPage(action.pageId);
    }

    public savePortraitCapture(action: Actions.SavePortraitCapture): void {
        void this.tools?.savePortrait(action);
    }

    public togglePageCapture(action: Actions.TogglePageCapture): void {
        this.tools?.toggleCapture(action.pageId);
    }

    // #endregion
}
