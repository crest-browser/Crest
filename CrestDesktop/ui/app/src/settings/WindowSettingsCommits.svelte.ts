import {
    type BrowsingDataClearing,
    type Intent,
    type SettingsPageContent,
    SettingsPageEdit,
    type SettingsSpaceTabEdit,
    type WebsiteDataRemoval,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../Session";
import type { WindowQuestion } from "../shell/questions/WindowQuestion";
import { WindowQuestions } from "../shell/questions/WindowQuestions.svelte";
import { SettingsCommits } from "./SettingsCommits";
import { SettingsRequestQuestion } from "./SettingsRequestQuestion";

// #region Types

type Edit = SettingsPageEdit | SettingsSpaceTabEdit;

// #endregion

/** The page that asked a question owns its reply, even when the same window opens another page. */
export class WindowSettingsCommits extends SettingsCommits {
    // #region Variables

    public readonly session: Session;
    private readonly workspaceId: string;
    private readonly question: (edit: Intent) => Edit;
    private retired = $state(false);
    private prompt?: WindowQuestion;

    public get isCurrent(): boolean {
        return !this.retired && !this.session.closing.current && this.session.workspaceId === this.workspaceId;
    }

    // #endregion

    // #region Constructors

    protected constructor(session: Session, workspaceId: string, question: (edit: Intent) => Edit) {
        super(session);
        this.session = session;
        this.workspaceId = workspaceId;
        this.question = question;
    }

    // #endregion

    // #region Actions - Pages

    public static forPage(session: Session, page: SettingsPageContent): WindowSettingsCommits {
        const { destination, workspaceId, systemFeatures } = page;
        const { windowId } = session;
        return new WindowSettingsCommits(session, workspaceId, (edit) =>
            SettingsPageEdit({ destination, workspaceId, windowId, systemFeatures, edit }),
        );
    }

    // #endregion

    // #region Actions - Editing

    public present(prompt: WindowQuestion): void {
        if (!this.isCurrent) return;
        this.prompt = prompt;
        WindowQuestions.of(this.session)?.ask(prompt);
    }

    public retire(): void {
        this.retired = true;
        if (this.prompt) WindowQuestions.of(this.session)?.cancel(this.prompt);
    }

    public override request(edit: Intent): Promise<boolean> {
        return this.resolve(this.question(edit));
    }

    /** Only send a confirmed edit when the live page still asks the same question. */
    protected async resolve(
        question: Edit | BrowsingDataClearing | WebsiteDataRemoval,
        perform: (intent: Intent) => Promise<boolean> | void = (intent) => super.accepted(intent),
        asked?: SettingsRequestQuestion,
    ): Promise<boolean> {
        if (!this.isCurrent) return false;
        try {
            const answer = await this.session.core.query(question);
            const change = "change" in answer ? answer.change : answer;
            if (!this.isCurrent || !change || !("intent" in change)) return false;
            if (asked && (!("confirmTitle" in change) || !asked.matches(change))) return false;
            if (!asked && "confirmTitle" in change) {
                this.present(
                    new SettingsRequestQuestion(change, this, (shown) => {
                        void this.resolve(question, perform, shown);
                    }),
                );
                return false;
            }
            return perform(change.intent) ?? false;
        } catch (error) {
            if (error instanceof CoreRejection) return false;
            throw error;
        }
    }

    // #endregion
}
