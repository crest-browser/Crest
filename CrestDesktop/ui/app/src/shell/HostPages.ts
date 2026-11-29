import { type InspectorPanel, OpenInspector, RefreshPageIcon, ReleasePage } from "@crest/contracts";

import type { Session } from "../boot";
import { Browsing } from "../browsing";
import { pageTools } from "./page-tools";

/**
 * The work a window asks a page's engine for once the core has decided it:
 * reloading, stopping, finding, inspecting, fetching its icon again and
 * putting pages away, as the Mac's `BrowserPage` does on its own page.
 */
export class HostPages {
    // #region Variables

    private readonly session: Session;
    private readonly browsing: Browsing;

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
        this.browsing = new Browsing(session);
    }

    // #endregion

    // #region Actions - Loading

    /** Loads the page again, from the network as well when `bypassesCache`. */
    public reload(pageId: string, bypassesCache: boolean): void {
        void this.browsing.reload(pageId, bypassesCache);
    }

    public stop(pageId: string): void {
        void this.browsing.stop(pageId);
    }

    /** Asks the page for its icon again. */
    public refreshIcon(pageId: string): void {
        void this.session.core.request(RefreshPageIcon({ pageId })).catch(() => undefined);
    }

    /** Puts away the live pages of `tabIds`, keeping each page's state for when its tab shows again. */
    public unload(tabIds: readonly string[]): void {
        for (const page of this.session.core.state.pages.values()) {
            if (!page.tabId || !tabIds.includes(page.tabId)) continue;
            void this.session.core.send(ReleasePage({ pageId: page.id, keepsState: true })).catch(() => undefined);
        }
    }

    // #endregion

    // #region Actions - Find

    /** Shows the page's find bar and gives it the keyboard. */
    public presentFind(pageId: string): void {
        pageTools.present(pageId, true);
    }

    /** Moves to the next or previous match of the query there is to find again on the page. */
    public findAgain(pageId: string, backwards: boolean): void {
        pageTools.findAgain(this.session.core, pageId, backwards, true);
    }

    // #endregion

    // #region Actions - Developer Tools

    /** Shows the web inspector for the page, on `panel` or on whichever panel was open last. */
    public inspect(pageId: string, panel: InspectorPanel | null): void {
        void this.session.core.request(OpenInspector({ pageId, panel })).catch(() => undefined);
    }

    // #endregion
}
