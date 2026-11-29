import {
    type DataRetention,
    DataRetention as Retention,
    type DataRetentionPreferences,
    SetBrowsingPreferences,
    type SpaceState,
    SweepExpiredRecords,
} from "@crest/contracts";

import type { Session } from "../boot";
import { WindowQuestions } from "../shell/questions/WindowQuestions.svelte";
import { RetentionShortening } from "./RetentionShortening";
import { send } from "./space-privacy.svelte";

// #region Types

/** BrowserDataRetentionCategory: each record a Space keeps for a while, and what its cleanup deletes. */
export interface RetentionCategory {
    readonly field: keyof DataRetentionPreferences;
    readonly title: string;
    readonly records: string;
}

// #endregion

/**
 * How long a Space keeps each record, as the Mac's
 * BrowserDataRetentionSettingsSection: choosing a time sends it, and a
 * shorter time, which deletes what is older at once, asks first on the
 * window's question sheet. A change sent and not answered yet is carried by
 * a change to another category, so one never undoes the other.
 */
export class RetentionChoices {
    // #region Static Variables

    /** Each record a Space keeps for a while, in the Mac's order. */
    public static readonly categories: readonly RetentionCategory[] = [
        { field: "history", title: "History", records: "history entries" },
        { field: "archive", title: "Archived Tabs", records: "archived tabs" },
        { field: "downloads", title: "Download Records", records: "download records" },
    ];

    /** The times a record can be kept, as the menu offers them. */
    public static readonly choices = Retention.all.map((value) => ({ value, label: value.title }));

    // #endregion

    // #region Variables

    private readonly session: Session;

    /** Changes sent and not answered yet. */
    private sending: Partial<Record<keyof DataRetentionPreferences, DataRetention>> = {};

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
    }

    // #endregion

    // #region Actions - Choosing

    /** `space` keeps `category`'s records for `proposed`, asking first where that deletes some at once. */
    public choose(space: SpaceState, category: RetentionCategory, proposed: DataRetention): void {
        const current = space.settings.browsingPreferences.dataRetention[category.field];
        if (proposed === current) return;
        if ((proposed.lifetime ?? Infinity) >= (current.lifetime ?? Infinity)) {
            this.apply(space, category, proposed);
            return;
        }
        WindowQuestions.of(this.session)?.ask(new RetentionShortening(this, space, category, proposed));
    }

    /** Sends that `space` keeps `category`'s records for `proposed`, then sweeps what has expired. */
    public apply(asked: SpaceState, category: RetentionCategory, proposed: DataRetention): void {
        const session = this.session;
        // The Space as the core holds it now, since a question may have waited meanwhile.
        const space = session.core.state.space(session.workspaceId, asked.id) ?? asked;
        const preferences = space.settings.browsingPreferences;
        this.sending = { ...this.sending, [category.field]: proposed };
        const sent = this.sending;
        void send(
            session,
            SetBrowsingPreferences({
                workspaceId: session.workspaceId,
                spaceId: space.id,
                currentTabCleanup: preferences.currentTabCleanup,
                contentBlocking: preferences.contentBlocking,
                dataRetention: { ...preferences.dataRetention, ...sent },
            }),
        ).then((kept) => {
            this.settle(sent);
            return kept && send(session, SweepExpiredRecords({ workspaceId: session.workspaceId }));
        });
    }

    /** Once answered, the Space's own settings hold what `sent` carried; a later change to the same category stays. */
    private settle(sent: Partial<Record<keyof DataRetentionPreferences, DataRetention>>): void {
        const still = { ...this.sending };
        for (const key of Object.keys(sent) as (keyof DataRetentionPreferences)[]) {
            if (still[key] === sent[key]) delete still[key];
        }
        this.sending = still;
    }

    // #endregion
}
