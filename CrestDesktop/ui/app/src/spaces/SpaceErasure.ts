import {
    ChangeResponder,
    DeleteProfileData,
    FinishDeletingSpace,
    type Intent,
    messageOfRejection,
    ReleasePage,
    type SpaceDeletionBegan,
    SpaceDeletionQueue,
    type SpaceDeletionState,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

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
export class SpaceErasure extends ChangeResponder<void, SpaceDeletionBegan> {
    // #region Variables

    private readonly session: Session;
    private readonly active = new Map<string, Promise<void>>();

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        super();
        this.session = session;
    }

    // #endregion

    // #region Actions - Erasing

    /**
     * Finishes each Space deletion a previous launch began, once each; one
     * that fails waits for the next launch.
     */
    public async finishAll(): Promise<void> {
        if (this.session.core.state.workspaces.get(this.session.workspaceId)?.spaceDeletions.length)
            await this.finishPending();
    }

    /**
     * Sends `intent` (which records one or more pending deletions in the core),
     * then resumes pending work. Reports failures for the confirmed deletion
     * while older independent failures stay pending for another attempt.
     */
    public async finishAfter(intent: Intent, spaceId: string): Promise<void> {
        const changes = await this.session.core.send(intent);
        let request: SpaceDeletionBegan | undefined;
        for (const change of changes) {
            const began = this.respond(change);
            if (began?.spaceId === spaceId) request = began;
        }
        await this.finishPending(request);
    }

    public override spaceDeletionBegan(change: SpaceDeletionBegan): SpaceDeletionBegan | undefined {
        if (change.workspaceId === this.session.workspaceId && change.windowId === this.session.windowId) return change;
        return undefined;
    }

    private async finishPending(request?: SpaceDeletionBegan): Promise<void> {
        const { core, workspaceId } = this.session;
        const query = SpaceDeletionQueue({ workspaceId });
        let queue = await core.query(query);
        const remaining = new Set(queue.map(({ deletion }) => deletion.id));
        const failures = new Map<string, unknown>();
        for (;;) {
            const next = queue.find((entry) => entry.ready && remaining.has(entry.deletion.id));
            if (!next) break;
            const { deletion } = next;
            remaining.delete(deletion.id);
            try {
                await this.finish(deletion);
            } catch (error: unknown) {
                failures.set(deletion.id, error);
            }
            queue = await core.query(query);
        }
        if (!request) return;
        const requested = new Set(request.operationIds);
        const pending = queue.map((entry) => entry.deletion).filter((deletion) => requested.has(deletion.id));
        if (!pending.length) return;
        const spaces = core.state.workspaces.get(workspaceId)?.spaces;
        const names = pending.map((entry) => spaces?.get(entry.spaceId)?.settings.name ?? "Space");
        const progress = pending.some((entry) => entry.spaceId === request.spaceId)
            ? ""
            : "The primary Space was removed. ";
        const error = failures.get(pending[0].id);
        const reason =
            error instanceof CoreRejection
                ? messageOfRejection(error.rejection)
                : error instanceof Error
                  ? error.message
                  : null;
        throw new Error(
            `${progress}Deletion is still pending for ${names.join(", ")}. ${reason ?? "An earlier Space deletion must finish first."} Crest will retry at the next launch.`,
        );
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

    // #endregion
}
