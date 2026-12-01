import { untrack } from "svelte";

import { PageContentMenu, type PageContentMenuAnswer } from "@crest/contracts";
import type { ShellPageMenu, ShellTransport } from "@crest/core-client";

import type { Session } from "../../Session";
import type { WindowClipboard } from "../../WindowClipboard";
import type { CoreMenuPresenter } from "./CoreMenuPresenter";
import { EnginePageMenu } from "./EnginePageMenu";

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

    // #endregion

    // #region Constructors

    public constructor(session: Session, presenter: CoreMenuPresenter, clipboard: WindowClipboard) {
        this.session = session;
        this.presenter = presenter;
        this.clipboard = clipboard;
        $effect(() => untrack(() => this.listen()));
    }

    // #endregion

    // #region Actions - Presenting

    /** Hears the page menus the shell hands this window while it stays; answers the call that stops. */
    private listen(): (() => void) | undefined {
        const shell = this.session.shell;
        if (!shell) return undefined;
        shell.onPageMenu = (menu): void => void this.present(shell, menu);
        return (): void => {
            shell.onPageMenu = undefined;
        };
    }

    /** Shows `menu` with Crest's rows, and tells the engine how it ended once it has gone. */
    private async present(shell: ShellTransport, menu: ShellPageMenu): Promise<void> {
        const page = new EnginePageMenu(this.session, shell, this.presenter, this.clipboard, menu);
        try {
            const crest = await this.session.core
                .query(
                    PageContentMenu({
                        windowId: this.session.windowId,
                        pageId: menu.page,
                        linkUrl: menu.params.linkUrl || null,
                        selectionText: menu.params.selectionText || null,
                        isMainFrame: menu.params.isMainFrame,
                    }),
                )
                .catch(() => WindowPageMenus.noRows);
            await this.presenter.layer.present({ clientX: menu.params.x, clientY: menu.params.y }, page.lines(crest));
        } finally {
            page.finish();
        }
    }

    // #endregion
}
