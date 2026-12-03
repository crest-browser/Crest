import { MoveSplitMember, ResizeSplitColumns } from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../Session";
import type { SpaceCards } from "./SpaceCards";
import { SplitColumnLayout } from "./SplitColumnLayout";

/** Saves a column resize in the window that drew it, with the exact ordered membership. */
export class WindowSplitColumns {
    // #region Variables

    private readonly session: Session;

    /** The window whose page row the sidebar's lift aims into. */
    public get windowId(): string {
        return this.session.windowId;
    }

    // #endregion

    // #region Constructors

    /** Takes the open window that owns the settled shares. */
    public constructor(session: Session) {
        this.session = session;
    }

    // #endregion

    // #region Actions - Resizing

    /** Saves a draft if its original members still belong to the split in this window. */
    public async save(groupId: string, members: readonly string[], shares: readonly number[]): Promise<void> {
        const { core, windowId } = this.session;
        await core.sendQuietly(ResizeSplitColumns({ windowId, groupId, shares, expectedMembers: members }));
    }

    // #endregion

    // #region Actions - Reordering

    /** Reorders the existing split only while this window still shows the captured members. */
    public async move(spaceId: string, cards: SpaceCards, tabId: string, index: number): Promise<void> {
        const { core, state, windowId, workspaceId } = this.session;
        const window = state.windows.get(windowId);
        const shown = window?.cards.find((entry) => entry.spaceId === spaceId);
        if (
            window?.shownSpaceId !== spaceId ||
            !shown ||
            shown.splitGroupId !== cards.groupId ||
            !SplitColumnLayout.sameMembers(shown.tabIds, cards.tabIds)
        )
            return;
        // Release the drag even if the window misses the core's reply.
        const signal = AbortSignal.timeout(5000);
        try {
            await core.send(MoveSplitMember({ workspaceId, spaceId, tabId, index }), signal);
        } catch (error) {
            if (!signal.aborted && !(error instanceof CoreRejection)) throw error;
        }
    }

    // #endregion
}
