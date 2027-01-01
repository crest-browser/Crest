import { OpenTab, RestoreTabPage, TabOpening, TabPlacement } from "@crest/contracts";

import type { PageMenuTabs } from "../shell/ContextMenu/PageMenuTabs";
import type { QuickWindowModel } from "./QuickWindowModel.svelte";

/**
 * Where a Quick Window's page menu opens a new tab: behind the tab the
 * browser window beside it shows, in the Quick Window's own Space, where it
 * loads at once. The Quick Window stays in front.
 */
export class QuickWindowTabs implements PageMenuTabs {
    // #region Static Variables

    /** The addresses a tab loads by themselves; a page's own `blob:` or `data:` image needs that page. */
    private static readonly schemes: ReadonlySet<string> = new Set(["http:", "https:"]);

    // #endregion

    // #region Variables

    private readonly window: QuickWindowModel;

    // #endregion

    // #region Constructors

    public constructor(window: QuickWindowModel) {
        this.window = window;
    }

    // #endregion

    // #region Actions - Opening

    public canOpen(address: string): boolean {
        return QuickWindowTabs.schemes.has(URL.parse(address)?.protocol ?? "");
    }

    public open(address: string): void {
        void this.openBehind(address).catch(() => undefined);
    }

    /** Opens the tab in the browser window beside the Quick Window, which opens when none is there. */
    private async openBehind(address: string): Promise<void> {
        const { session, spaceId } = this.window;
        const { core, workspaceId } = session;
        const windowId = await this.window.browserForTab();
        if (!windowId) return;
        const tabId = crypto.randomUUID();
        await core.send(
            OpenTab({
                workspaceId,
                windowId,
                spaceId,
                tabId,
                content: { address, view: null, title: null },
                placement: TabPlacement.current,
                afterTabId: null,
                shows: false,
                opening: TabOpening.link,
            }),
        );
        await core.send(RestoreTabPage({ pageId: crypto.randomUUID(), workspaceId, spaceId, tabId, windowId }));
    }

    // #endregion
}
