import { untrack } from "svelte";

import { AdoptLinkPreferences } from "@crest/contracts";

import type { Session } from "../Session";
import { coreState } from "../use-core";

/**
 * The device's link preferences, adopted once from what this platform kept
 * before the core held them, as the panes that show link switches have always
 * asked before showing them: until the core publishes them, a page waits
 * rather than show a switch the adoption would then move.
 */
export class LinkPreferencesAdoption {
    // #region Variables

    private readonly session: Session;

    /** Whether the core publishes the device's link preferences. */
    public readonly isAdopted = $derived.by(() => coreState(this.session).links !== null);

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
        await this.session.core.send(AdoptLinkPreferences({ preferences: null })).catch(() => undefined);
    }

    private adopt(): void {
        if (this.isAdopted) return;
        untrack(() => void this.adopted());
    }

    // #endregion
}
