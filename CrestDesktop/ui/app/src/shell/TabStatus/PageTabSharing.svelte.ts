import { StopTabSharing, type TabSharingPageFacts } from "@crest/contracts";
import type { CrestCore } from "@crest/core-client";

import type { Session } from "../../Session";

/**
 * Which of the window's pages take part in tab sharing, as the Mac's
 * `BrowserPage.isSharedAsTab` and `isSharingTab` follow `corePage.live.tabSharing`:
 * a page another page shares as a tab, and a page that shares another tab.
 */
export class PageTabSharing {
    // #region Static Variables

    /** The tab sharing the window's pages take part in. */
    public static readonly shared = new PageTabSharing();

    // #endregion

    // #region Actions - Reading

    /** Whether another page shares the page `pageId` as a tab. */
    public isShared(session: Session, pageId: string | null): boolean {
        return !!pageId && (this.factsOf(session, pageId)?.sharedByPageIds.length ?? 0) > 0;
    }

    /** Whether the page `pageId` shares another tab. */
    public isSharing(session: Session, pageId: string | null): boolean {
        return !!pageId && (this.factsOf(session, pageId)?.sessions.length ?? 0) > 0;
    }

    /** Whether the page takes part in tab sharing either way. */
    public takesPart(session: Session, pageId: string | null): boolean {
        return this.isShared(session, pageId) || this.isSharing(session, pageId);
    }

    /** Whether a page of the tab `tabId` takes part in tab sharing, which its menu offers to stop. */
    public tabTakesPart(session: Session, tabId: string): boolean {
        return this.pagesOf(session, tabId).some((pageId) => this.takesPart(session, pageId));
    }

    private pagesOf(session: Session, tabId: string): readonly string[] {
        return [...session.state.pages.values()]
            .filter((page) => page.tabId === tabId && page.workspaceId === session.workspaceId)
            .map((page) => page.id);
    }

    private factsOf(session: Session, pageId: string): TabSharingPageFacts | null {
        return session.state.pages.get(pageId)?.live.tabSharing ?? null;
    }

    // #endregion

    // #region Actions - Sharing

    /** Stops every tab sharing the page takes part in, as the shared tab or as the page that shares one. */
    public stop(core: CrestCore, pageId: string): void {
        void core.request(StopTabSharing({ pageId })).catch(() => false);
    }

    /** Stops the tab sharing the pages of the tab `tabId` take part in, as its menu's Stop Sharing asks. */
    public stopTab(session: Session, tabId: string): void {
        for (const pageId of this.pagesOf(session, tabId)) {
            if (this.takesPart(session, pageId)) this.stop(session.core, pageId);
        }
    }

    // #endregion
}
