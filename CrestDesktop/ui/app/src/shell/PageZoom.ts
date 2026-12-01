import { SvelteMap } from "svelte/reactivity";

import { ZoomPage } from "@crest/contracts";
import type { CrestCore } from "@crest/core-client";

import { WindowNotices } from "../WindowNotices";

/**
 * The zoom each page this window shows was last set to, as the Mac's
 * `BrowserPage` keeps its page's zoom: the core decides each step and the
 * default (`ApplyPageZoom`), the engine zooms the page, and the window says
 * where it went. The zoom a page was set to is the live fact the core reads
 * the next step from.
 */
export class PageZoom {
    // #region Static Variables

    /** The notice that says where a zoom went, which the next zoom replaces. */
    private static readonly noticeKey = "page-zoom";

    // #endregion

    // #region Variables

    private readonly core: CrestCore;
    private readonly factors = new SvelteMap<string, number>();

    // #endregion

    // #region Constructors

    public constructor(core: CrestCore) {
        this.core = core;
    }

    // #endregion

    // #region Actions - Zoom

    /** The zoom the page was last set to in this window, or null before it was set. */
    public factor(pageId: string): number | null {
        return this.factors.get(pageId) ?? null;
    }

    /** Zooms the page to `factor` and says so as `percent`, once its engine has. */
    public apply(pageId: string, factor: number, percent: number): void {
        void this.core.request(ZoomPage({ pageId, factor })).then(
            (zoomed) => zoomed && this.applied(pageId, factor, percent),
            () => undefined,
        );
    }

    private applied(pageId: string, factor: number, percent: number): void {
        this.factors.set(pageId, factor);
        const label = `${percent}%`;
        WindowNotices.shared.post({
            message: label,
            symbol: "textformat.size",
            key: PageZoom.noticeKey,
            accessibilityLabel: `Page zoom ${label}`,
        });
    }

    // #endregion
}
