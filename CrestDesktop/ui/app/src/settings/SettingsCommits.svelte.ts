import {
    type Intent,
    performSettingsCommit,
    type SettingsCommit,
    type SettingsCommitPerformer,
    type SettingsConfirmedCommit,
    type SettingsImmediateCommit,
} from "@crest/contracts";

import type { Session } from "../boot";

/**
 * What changing a row of a Settings page the core describes does
 * (`SettingsCommit`): an immediate commit sends its intent as the core wrote
 * it, and a confirmed one asks first, in the dialog the core worded, as the
 * Mac's confirmation dialogs do, and sends it once the person confirms. A refused intent
 * changes nothing, so the row keeps showing the core's value.
 */
export class SettingsCommits implements SettingsCommitPerformer {
    // #region Variables

    private readonly session: Session;
    private asked = $state.raw<SettingsConfirmedCommit | null>(null);
    private lastAsked = $state.raw<SettingsConfirmedCommit | null>(null);

    /** Whether a question waits for the person's answer. */
    public get isAsking(): boolean {
        return this.asked !== null;
    }

    /** The question the dialog shows, kept while the dialog goes once answered. */
    public get question(): SettingsConfirmedCommit | null {
        return this.asked ?? this.lastAsked;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
    }

    // #endregion

    // #region Actions - Committing

    /** Does what changing a row commits. */
    public commit(change: SettingsCommit): void {
        performSettingsCommit(change, this);
    }

    public settingsImmediateCommit(change: SettingsImmediateCommit): void {
        this.send(change.intent);
    }

    public settingsConfirmedCommit(change: SettingsConfirmedCommit): void {
        this.asked = change;
        this.lastAsked = change;
    }

    /** Sends the intent of the question asked, which the person confirmed. */
    public confirm(): void {
        const confirmed = this.asked;
        this.asked = null;
        if (confirmed) this.send(confirmed.intent);
    }

    /** Puts the question away and sends nothing. */
    public cancel(): void {
        this.asked = null;
    }

    private send(intent: Intent): void {
        void this.session.core.send(intent).catch(() => undefined);
    }

    // #endregion

    // #region Mutators

    /** Keeps the question while the dialog stays open; a dialog the person closed cancels it. */
    public setAsking(asking: boolean): void {
        if (!asking) this.cancel();
    }

    // #endregion
}
