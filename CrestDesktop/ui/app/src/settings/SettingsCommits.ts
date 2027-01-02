import {
    type Intent,
    performSettingsCommit,
    SetSettingsNumber,
    type SettingsCommit,
    type SettingsNumberTarget,
} from "@crest/contracts";

import { SettingsIntent } from "./SettingsIntent";

/** A bundled page lets its native host resolve edits and present the core's confirmations. */
export class SettingsCommits extends SettingsIntent {
    // #region Actions - Presenting

    /** Resolve a custom control's edit against the live page. */
    public request(edit: Intent): Promise<boolean> {
        return this.accepted(edit);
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
            settingsConfirmedCommit: ({ intent }) => {
                sent = this.request(intent).then(() => false);
            },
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
