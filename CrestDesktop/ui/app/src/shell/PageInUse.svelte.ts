import { ShowPage } from "@crest/contracts";

import type { Session } from "../Session";
import { WindowFrameState } from "./WindowFrameState";

/** The page a surface shows, and the element that embeds it. */
export interface PageInUseSource {
    /** The page the person can use here, or null while the surface shows none or is behind another. */
    readonly pageId: string | null;
    readonly element: HTMLElement | undefined;
}

/**
 * Tells the engine which page of the active window is in use, as the Mac's page does when it shows
 * (ChromiumNativePage's `show(in:takingFocus:)`). The engine holds a site's permission question back until its page is
 * the one in use, and takes only a window's first page for that by itself: an embedded page's focus never reaches it.
 */
export class PageInUse {
    // #region Variables

    private readonly session: Session;
    private readonly source: PageInUseSource;

    // #endregion

    // #region Constructors

    /** Follows the page `source` shows, and the keyboard as it moves to that page. */
    public constructor(session: Session, source: PageInUseSource) {
        this.session = session;
        this.source = source;
        $effect(() => this.follow());
    }

    // #endregion

    // #region Actions - Following

    /** Only the active window reports, since the engine also gives the page's window the keyboard. */
    private follow(): (() => void) | void {
        const { shell } = this.session;
        const { pageId, element } = this.source;
        if (!shell || !pageId || !element || !WindowFrameState.frameOf(shell).active) return;
        const report = (): void => void this.session.core.request(ShowPage({ pageId })).catch(() => undefined);
        const focused = document.activeElement;
        // A page that holds the keyboard, such as a Peek over this one, stays the one in use.
        if (!(focused instanceof HTMLEmbedElement) || focused === element) report();
        element.addEventListener("focus", report);
        return () => element.removeEventListener("focus", report);
    }

    // #endregion
}
