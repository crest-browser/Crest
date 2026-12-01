import { type Change, ChangeResponder, ReleasePage, type TabPagePutAway } from "@crest/contracts";

import type { Session } from "../Session";

/**
 * Releases each saved or pinned tab's live page when the core puts it away for
 * this window (`TabPagePutAway`), matching the Mac's
 * `BrowserPageOwner.followPutAwayPages`, keeping or discarding page state as
 * the core chose.
 */
export class PutAwayPages extends ChangeResponder {
    // #region Variables

    private readonly session: Session;

    // #endregion

    // #region Constructors

    /** Subscribes to the window's core change batches for its lifetime. */
    public constructor(session: Session) {
        super();
        this.session = session;
        $effect(() => session.core.state.subscribe((batch) => this.handleBatch(batch)));
    }

    // #endregion

    // #region Actions - Changes

    private handleBatch(batch: readonly Change[]): void {
        for (const change of batch) this.respond(change);
    }

    public override tabPagePutAway(change: TabPagePutAway): void {
        if (change.workspaceId !== this.session.workspaceId || change.windowId !== this.session.windowId) return;
        for (const page of this.session.core.state.pages.values()) {
            if (page.workspaceId !== change.workspaceId || page.tabId !== change.tabId || !page.phase.holdsEnginePage) {
                continue;
            }
            void this.session.core
                .send(ReleasePage({ pageId: page.id, keepsState: change.keepsState }))
                .catch(() => undefined);
        }
    }

    // #endregion
}
