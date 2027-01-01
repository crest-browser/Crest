import {
    type Intent,
    performSettingsCommit,
    SetSettingsNumber,
    type SettingsCommit,
    type SettingsConfirmedCommit,
    type SettingsDestination,
    type SettingsNumberTarget,
} from "@crest/contracts";

import { SettingsIntent } from "./SettingsIntent";

/** A bundled page lets its native host resolve edits and present the core's confirmations. */
export class SettingsCommits extends SettingsIntent {
    // #region Actions - Presenting

    /** Resolve a custom control's edit against the live page. */
    public request(_destination: SettingsDestination, edit: Intent): void {
        this.send(edit);
    }

    protected confirm(change: SettingsConfirmedCommit): void {
        this.send(change.intent);
    }

    // #endregion

    // #region Actions - Committing

    /** Only an accepted immediate edit permits a caller to continue with native work. */
    public commit(change: SettingsCommit): Promise<boolean> {
        let sent: Promise<boolean> | undefined;
        performSettingsCommit(change, {
            settingsImmediateCommit: ({ intent }) => {
                sent = this.accepted(intent);
            },
            settingsConfirmedCommit: (commit) => this.confirm(commit),
            settingsSequenceCommit: ({ commits }) => {
                for (const each of commits) void this.commit(each);
            },
        });
        return sent ?? Promise.resolve(false);
    }

    public setNumber(target: SettingsNumberTarget, value: number): Promise<boolean> {
        return this.accepted(SetSettingsNumber({ target, value }));
    }

    // #endregion
}
