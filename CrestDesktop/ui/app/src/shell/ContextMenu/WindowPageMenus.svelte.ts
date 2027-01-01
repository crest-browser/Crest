import { untrack } from "svelte";

import { PageContentMenu, type PageContentMenuAnswer } from "@crest/contracts";
import type { ShellPageMenu, ShellTransport } from "@crest/core-client";

import type { Session } from "../../Session";
import type { WindowClipboard } from "../../WindowClipboard";
import type { CoreMenuPresenter } from "./CoreMenuPresenter";
import { EnginePageMenu } from "./EnginePageMenu";
import type { PageMenuTabs } from "./PageMenuTabs";

/**
 * The context menus of the pages a window shows, which Crest's Chromium
 * hands the window to draw (`crestPageMenu`) rather than drawing its own, as
 * the Mac's pages put Crest's rows in their engine's menu: each opens where
 * the person asked for it, on the window's one menu layer, with Crest's rows
 * the core answers around the engine's. A window with no shell, as in a
 * development browser, hears of none.
 */
export class WindowPageMenus {
    // #region Static Variables

    /** Crest's rows where the core can't answer, which leaves the engine's own. */
    private static readonly noRows: PageContentMenuAnswer = { leading: [], trailing: [], leadsWithNewTab: false };

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly presenter: CoreMenuPresenter;
    private readonly clipboard: WindowClipboard;

    /** Where new tabs open from a window that shows none, or null where the engine opens them. */
    private readonly tabs: PageMenuTabs | null;

    // #endregion

    // #region Constructors

    public constructor(
        session: Session,
        presenter: CoreMenuPresenter,
        clipboard: WindowClipboard,
        tabs: PageMenuTabs | null = null,
    ) {
        this.session = session;
        this.presenter = presenter;
        this.clipboard = clipboard;
        this.tabs = tabs;
        $effect(() => {
            const shell = this.session.shell;
            if (shell) return untrack(() => this.listen(shell));
        });
    }

    // #endregion

    // #region Actions - Presenting

    /** Hears the page menus the shell hands this window while it stays; answers the call that stops. */
    private listen(shell: ShellTransport): () => void {
        const lifetime = new AbortController();
        shell.onPageMenu = (menu): void => void this.present(shell, menu, lifetime.signal);
        return (): void => {
            lifetime.abort();
            shell.onPageMenu = undefined;
        };
    }

    /** Shows `menu` with Crest's rows, and tells the engine how it ended once it has gone. */
    private async present(shell: ShellTransport, menu: ShellPageMenu, signal: AbortSignal): Promise<void> {
        const page = new EnginePageMenu(this.session, shell, this.presenter, this.clipboard, this.tabs, menu);
        try {
            const crest = await this.session.core
                .query(
                    PageContentMenu({
                        windowId: this.session.windowId,
                        pageId: menu.page,
                        linkUrl: menu.params.linkUrl || null,
                        selectionText: menu.params.selectionText || null,
                        isMainFrame: menu.params.isMainFrame,
                        canCheckSpelling: menu.params.canCheckSpelling,
                    }),
                )
                .catch(() => WindowPageMenus.noRows);
            if (!signal.aborted)
                await this.presenter.layer.present(
                    { clientX: menu.params.x, clientY: menu.params.y },
                    page.lines(crest),
                );
        } finally {
            page.finish();
        }
    }

    // #endregion
}
