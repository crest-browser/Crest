import {
    DeleteProfileData,
    FinishDeletingSpace,
    type Intent,
    ReleasePage,
    type SpaceDeletionState,
} from "@crest/contracts";

import type { Session } from "../Session";
import { SiteDataAnswers } from "../shell/SiteDataAnswers";
import { TabIconStore } from "../TabIconStore";

/**
 * Finishes Space deletions the core has recorded in `SessionState.SpaceDeletions`,
 * matching the Mac's `BrowserStore.deleteSpace` and `resumePendingSpaceDeletions`:
 * releases pages, forgets tab icons, asks every engine to erase each profile in
 * `deletion.erasing`, and sends `FinishDeletingSpace`. The core handles the
 * native vault before it removes the pending deletion.
 */
export class SpaceErasure {
    // #region Variables

    private readonly session: Session;
    private readonly active = new Map<string, Promise<void>>();

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
    }

    // #endregion

    // #region Actions - Erasing

    /**
     * Finishes each Space deletion a previous launch began, once each; one
     * that fails waits for the next launch.
     */
    public async finishAll(): Promise<void> {
        await this.finishPending();
    }

    /**
     * Sends `intent` (which records one or more pending deletions in the core),
     * then resumes pending work. Reports failures for the confirmed deletion
     * while older independent failures stay pending for another attempt.
     */
    public async finishAfter(intent: Intent, spaceId: string): Promise<void> {
        const previous = this.pendingDeletions();
        const previousIds = new Set(previous.map((entry) => entry.id));
        const requested = new Set(previous.filter((entry) => entry.spaceId === spaceId).map((entry) => entry.id));
        const changes = await this.session.core.send(intent);
        for (const change of changes) {
            if (!("spaceDeletions" in change) || change.workspaceId !== this.session.workspaceId) continue;
            for (const entry of change.spaceDeletions) {
                if (!previousIds.has(entry.id)) requested.add(entry.id);
            }
        }
        const failures = await this.finishPending();
        for (const entry of this.pendingDeletions()) {
            if (!requested.has(entry.id)) continue;
            if (failures.has(entry.id)) throw failures.get(entry.id);
            throw new Error("An earlier Space deletion must finish first.");
        }
    }

    private async finishPending(): Promise<ReadonlyMap<string, unknown>> {
        const remaining = new Set(this.pendingDeletions().map((entry) => entry.id));
        const failures = new Map<string, unknown>();
        for (;;) {
            const deletions = this.pendingDeletions();
            const successors = new Set(deletions.map((entry) => entry.successorId));
            const ready = deletions.find((entry) => remaining.has(entry.id) && !successors.has(entry.spaceId));
            if (!ready) return failures;
            remaining.delete(ready.id);
            try {
                await this.finish(ready);
            } catch (error: unknown) {
                failures.set(ready.id, error);
            }
        }
    }

    /** Runs the erasure for `entry`, waiting on an in-flight run for the same Space instead of starting twice. */
    private finish(entry: SpaceDeletionState): Promise<void> {
        const running = this.active.get(entry.spaceId);
        if (running) return running;
        const promise = this.eraseAndFinish(entry).finally(() => this.active.delete(entry.spaceId));
        this.active.set(entry.spaceId, promise);
        return promise;
    }

    private async eraseAndFinish(entry: SpaceDeletionState): Promise<void> {
        const { core, workspaceId, windowId } = this.session;
        const workspace = core.state.workspaces.get(workspaceId);
        const tabIds = workspace?.spaces.get(entry.spaceId)?.tabs.map((tab) => tab.id) ?? [];
        await this.releasePages(entry);
        void TabIconStore.shared.forget(tabIds);
        const ephemeral = workspace?.kind.isPrivate ?? false;
        for (const profileId of entry.erasing) {
            const requestId = crypto.randomUUID();
            await core.send(DeleteProfileData({ requestId, profileId, ephemeral }));
            if (!(await new SiteDataAnswers(core).deletion(requestId)))
                throw new Error("Crest couldn’t erase this Space’s browser data.");
        }
        await core.send(FinishDeletingSpace({ workspaceId, windowId, spaceId: entry.spaceId, operationId: entry.id }));
    }

    private async releasePages(entry: SpaceDeletionState): Promise<void> {
        const erasing = new Set(entry.erasing);
        const spaces = this.session.core.state.workspaces.get(this.session.workspaceId)?.spaces;
        for (const page of [...this.session.core.state.pages.values()]) {
            const profileId = spaces?.get(page.spaceId)?.profileId;
            if (page.spaceId !== entry.spaceId && !(profileId && erasing.has(profileId))) continue;
            await this.session.core.send(ReleasePage({ pageId: page.id, keepsState: false })).catch(() => undefined);
        }
    }

    private pendingDeletions(): readonly SpaceDeletionState[] {
        return this.session.core.state.workspaces.get(this.session.workspaceId)?.spaceDeletions ?? [];
    }

    // #endregion
}
