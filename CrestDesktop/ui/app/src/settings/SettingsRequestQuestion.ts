import type { SettingsConfirmedCommit } from "@crest/contracts";

import { WindowQuestion } from "../shell/questions/WindowQuestion";
import type { SpaceSettingsCommits } from "./SpaceSettingsCommits.svelte";

/** A Space's question belongs to the tab and profile which asked it. */
export class SettingsRequestQuestion extends WindowQuestion {
    // #region Variables

    private readonly owner: SpaceSettingsCommits;
    private readonly accept: (shown: SettingsRequestQuestion) => void;

    public override get isMoot(): boolean {
        return !this.owner.isCurrent;
    }

    // #endregion

    // #region Constructors

    public constructor(
        commit: SettingsConfirmedCommit,
        owner: SpaceSettingsCommits,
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
