import type { SettingsConfirmedCommit } from "@crest/contracts";

import { WindowQuestion } from "../shell/questions/WindowQuestion";
import type { WindowSettingsCommits } from "./WindowSettingsCommits.svelte";

/** A confirmation belongs to its original Settings page. */
export class SettingsRequestQuestion extends WindowQuestion {
    // #region Variables

    private readonly owner: WindowSettingsCommits;
    private readonly accept: (shown: SettingsRequestQuestion) => void;

    public override get isMoot(): boolean {
        return !this.owner.isCurrent;
    }

    // #endregion

    // #region Constructors

    public constructor(
        commit: SettingsConfirmedCommit,
        owner: WindowSettingsCommits,
        accept: (shown: SettingsRequestQuestion) => void,
    ) {
        super(commit);
        this.owner = owner;
        this.accept = accept;
    }

    // #endregion

    // #region Actions - Answers

    public matches(change: SettingsConfirmedCommit): boolean {
        return (
            this.title === change.title &&
            this.message === change.message &&
            this.confirmTitle === change.confirmTitle &&
            this.isDestructive === change.isDestructive
        );
    }

    public confirm(): void {
        if (!this.isMoot) this.accept(this);
    }

    // #endregion
}
