import { untrack } from "svelte";

import { CanSwitchSharedTab, type SharedTabSwitchOptions, SwitchSharedTab } from "@crest/contracts";

import type { Session } from "../../Session";

/**
 * The switch the window's Space offers now, as the core answers
 * `CanSwitchSharedTab`, as the Mac's `BrowserTabSharingOffer`: the capture to
 * move, the revision the offer was built from, and the page each tab it may
 * capture instead stands for. A Space running no capture that may switch
 * offers none, and so does a platform that shares no tabs.
 */
export class TabSharingOffer {
    // #region Variables

    private readonly session: Session;
    private readonly spaceId: () => string;
    private answer = $state.raw<{ spaceId: string; options: SharedTabSwitchOptions } | null>(null);

    /**
     * What the offer follows: every change the core publishes, since a capture
     * starting, changing or ending, a tab gaining a page and a page leaving the
     * Space each move it, and the offer is the core's to answer.
     */
    private get revision(): string {
        return `${this.spaceId()}|${this.session.coreVersion}`;
    }

    // #endregion

    // #region Constructors

    /** Follows `spaceId`'s offer for the window `session` shows. */
    public constructor(session: Session, spaceId: () => string) {
        this.session = session;
        this.spaceId = spaceId;
        $effect(() => {
            const revision = this.revision;
            untrack(() => void this.refresh(revision));
        });
    }

    // #endregion

    // #region Actions - Reading

    /** Whether the page `pageId` is one the Space's capture may share as its tab instead. */
    public offers(pageId: string | null): boolean {
        return !!pageId && this.options()?.destinations.includes(pageId) === true;
    }

    // #endregion

    // #region Actions - Sharing

    /**
     * Asks the Space's running share to capture the page `pageId` instead, with
     * the capture and revision the offer held when it was drawn. A page the
     * offer no longer names asks nothing.
     */
    public share(pageId: string | null): void {
        const options = this.options();
        if (!pageId || !options?.capturingPageId || !options.sessionId || !options.destinations.includes(pageId))
            return;
        void this.session.core
            .sendQuietly(
                SwitchSharedTab({
                    capturingPageId: options.capturingPageId,
                    sessionId: options.sessionId,
                    revision: options.revision,
                    destinationPageId: pageId,
                    windowId: this.session.windowId,
                }),
            );
    }

    // #endregion

    // #region Actions - Following

    private options(): SharedTabSwitchOptions | null {
        return this.answer?.spaceId === this.spaceId() ? this.answer.options : null;
    }

    private async refresh(revision: string): Promise<void> {
        const spaceId = this.spaceId();
        const options = await this.session.core
            .query(CanSwitchSharedTab({ workspaceId: this.session.workspaceId, spaceId }))
            .catch(() => null);
        if (options && this.revision === revision) this.answer = { spaceId, options };
    }

    // #endregion
}
