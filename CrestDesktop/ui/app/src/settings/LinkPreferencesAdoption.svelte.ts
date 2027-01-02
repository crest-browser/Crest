import { untrack } from "svelte";

import { AdoptLinkPreferences } from "@crest/contracts";

import type { Session } from "../Session";

/**
 * The device's link preferences, adopted once from what this platform kept
 * before the core held them, as the panes that show link switches have always
 * asked before showing them: until the core publishes them, a page waits
 * rather than show a switch the adoption would then move.
 */
export class LinkPreferencesAdoption {
    // #region Static Variables

    private static readonly requests = new WeakMap<Session, Promise<void>>();

    // #endregion

    // #region Variables

    private readonly session: Session;

    public readonly current = $derived.by(() => this.session.links());

    /** Whether the core publishes the device's link preferences. */
    public readonly isAdopted = $derived(this.current !== null);

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
        $effect(() => this.adopt());
    }

    // #endregion

    // #region Actions - Adoption

    /** Answers once the core publishes the device's link preferences, adopting them first where it does not yet. */
    public async adopted(): Promise<void> {
        if (this.isAdopted) return;
        const requests = LinkPreferencesAdoption.requests;
        const pending = requests.get(this.session);
        if (pending) return pending;
        const request = this.session.core
            .sendQuietly(AdoptLinkPreferences({ preferences: null }))
            .then(() => undefined)
            .finally(() => requests.delete(this.session));
        requests.set(this.session, request);
        await request;
    }

    private adopt(): void {
        if (this.isAdopted) return;
        untrack(() => void this.adopted());
    }

    // #endregion
}
