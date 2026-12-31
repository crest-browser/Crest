import { type Change, ChangeResponder, type TabPagePutAway } from "@crest/contracts";

import { GettingStartedGuide } from "../guide/GettingStartedGuide.svelte";
import type { Session } from "../Session";
import { SettingsTabMemory } from "../settings/SettingsTabMemory";

/** Releases host-owned tab views when the core puts a page away. */
export class HostPages extends ChangeResponder {
    // #region Variables

    private readonly session: Session;

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        super();
        this.session = session;
    }

    // #endregion

    // #region Actions - Residency

    /** Follows the core's changes for views the shell hosts itself. */
    public observe(batch: readonly Change[]): void {
        for (const change of batch) this.respond(change);
    }

    public override tabPagePutAway(change: TabPagePutAway): void {
        const { windowId, workspaceId } = this.session;
        if (!change.releasesPage || change.windowId !== windowId || change.workspaceId !== workspaceId) return;
        SettingsTabMemory.shared.release(change.tabId);
        GettingStartedGuide.release(change.tabId);
    }

    // #endregion
}
