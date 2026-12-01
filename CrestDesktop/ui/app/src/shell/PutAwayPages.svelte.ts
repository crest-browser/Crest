import {
    type Change,
    ChangeResponder,
    ReleasePage,
    SitePermission,
    StopMediaCapture,
    type TabPagePutAway,
    type TabsChanged,
} from "@crest/contracts";

import type { Session } from "../Session";

/**
 * Releases each saved or pinned tab's live page when the core puts it away for
 * this window (`TabPagePutAway`), matching the Mac's
 * `BrowserPageOwner.followPutAwayPages`, keeping or discarding page state as
 * the core chose. An archived tab also stops sharing if its page stays live.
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

    /** A removed tab stops sharing even if its archived page stays loaded. */
    public override tabsChanged(change: TabsChanged): void {
        const { core, workspaceId } = this.session;
        if (change.workspaceId !== workspaceId || change.removed.length === 0) return;
        const removed = new Set(change.removed);
        // Moving a tab also removes it from one Space. It still has an owner
        // if another Space lists it in this batch, including across workspaces.
        for (const workspace of core.state.workspaces.values()) {
            for (const space of workspace.spaces.values()) {
                for (const tab of space.tabs) removed.delete(tab.id);
            }
        }
        if (removed.size === 0) return;
        for (const page of core.state.pages.values()) {
            if (
                page.workspaceId === workspaceId &&
                page.tabId &&
                removed.has(page.tabId) &&
                page.phase.holdsEnginePage
            ) {
                void core
                    .request(StopMediaCapture({ pageId: page.id, permission: SitePermission.screenSharing }))
                    .catch(() => false);
            }
        }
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
