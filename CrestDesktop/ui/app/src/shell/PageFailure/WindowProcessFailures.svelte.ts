import { SvelteSet } from "svelte/reactivity";

import {
    EnginePresentationResponder,
    type PageNavigationCommitted,
    type PageViewClosed,
    type PageViewReady,
    type PageViewUnavailable,
} from "@crest/contracts";

import { Browsing } from "../../core/Browsing";
import type { Session } from "../../Session";

/**
 * The window's pages whose engine couldn't create their view, as the Mac's
 * `BrowserPage.webContentFailureMessage` keeps them after
 * `BrowserPageCreationFailed`: a page shows its process failure from then
 * until its view is ready, it commits a navigation, it closes, or the person
 * tries again.
 */
export class WindowProcessFailures extends EnginePresentationResponder {
    // #region Variables

    private readonly browsing: Browsing;
    private readonly failed: SvelteSet<string>;

    // #endregion

    // #region Constructors

    /** Starts with no failed pages, for the window `session` opens. */
    public constructor(session: Session) {
        super();
        this.browsing = new Browsing(session);
        this.failed = new SvelteSet();
    }

    // #endregion

    // #region Actions - Reading

    /** Whether the page `pageId` shows its process failure. */
    public has(pageId: string): boolean {
        return this.failed.has(pageId);
    }

    // #endregion

    // #region Actions - Retrying

    /** Tries again to show the page, as the Mac's `BrowserPage.retryAfterProcessFailure` does. */
    public retry(pageId: string): void {
        this.failed.delete(pageId);
        void this.browsing.reload(pageId);
    }

    // #endregion

    // #region Actions - Engine reports

    public override pageViewUnavailable(report: PageViewUnavailable): void {
        this.failed.add(report.pageId);
    }

    public override pageViewReady(report: PageViewReady): void {
        this.failed.delete(report.pageId);
    }

    public override pageViewClosed(report: PageViewClosed): void {
        this.failed.delete(report.pageId);
    }

    public override pageNavigationCommitted(report: PageNavigationCommitted): void {
        this.failed.delete(report.pageId);
    }

    // #endregion
}
