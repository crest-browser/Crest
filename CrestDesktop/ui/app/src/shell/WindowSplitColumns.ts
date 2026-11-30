import { ResizeSplitColumns } from "@crest/contracts";

import type { Session } from "../Session";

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
}
