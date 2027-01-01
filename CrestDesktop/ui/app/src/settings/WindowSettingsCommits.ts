import {
    type Intent,
    type SettingsConfirmedCommit,
    type SettingsDestination,
    SettingsPageEdit,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../Session";
import { IntentQuestion } from "../shell/questions/IntentQuestion";
import { WindowQuestions } from "../shell/questions/WindowQuestions.svelte";
import { SettingsCommits } from "./SettingsCommits";

/** A browser window resolves custom edits with the core and owns its question sheet. */
export class WindowSettingsCommits extends SettingsCommits {
    // #region Variables

    private readonly session: Session;

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        super(session);
        this.session = session;
    }

    // #endregion

    // #region Actions - Presenting

    public override async request(destination: SettingsDestination, edit: Intent): Promise<void> {
        const { core, workspaceId, windowId } = this.session;
        const question = SettingsPageEdit({ destination, workspaceId, windowId, edit, systemFeatures: null });
        try {
            const answer = await core.query(question);
            if (answer.change) void this.commit(answer.change);
        } catch (error) {
            if (!(error instanceof CoreRejection)) throw error;
        }
    }

    protected override confirm(change: SettingsConfirmedCommit): void {
        WindowQuestions.of(this.session)?.ask(new IntentQuestion(this.session, change, change.intent));
    }

    // #endregion
}
