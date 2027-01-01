import {
    type BrowsingDataClearing,
    type Intent,
    type SettingsSpaceTabContent,
    SettingsSpaceTabEdit,
    type SpaceState,
    type WebsiteDataRemoval,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../Session";
import type { WindowQuestion } from "../shell/questions/WindowQuestion";
import { WindowQuestions } from "../shell/questions/WindowQuestions.svelte";
import { SpaceAccess } from "../spaces/SpaceAccess";
import { SettingsCommits } from "./SettingsCommits";
import { SettingsRequestQuestion } from "./SettingsRequestQuestion";

// #region Types

type Removal = BrowsingDataClearing | WebsiteDataRemoval;

// #endregion

/** The tab, Space and profile the person opened own every pending choice, prompt and system dialog. */
export class SpaceSettingsCommits extends SettingsCommits {
    // #region Variables

    private readonly page: SettingsSpaceTabContent;
    private readonly shown: () => SpaceState;
    private retired = $state(false);
    private prompt?: WindowQuestion;

    public readonly session: Session;
    public readonly profileId: string;
    public readonly spaceId: string;

    public get current(): SpaceState | undefined {
        if (this.retired || this.session.closing.current || this.session.workspaceId !== this.page.workspaceId) return;
        const shown = this.shown();
        if (shown.id !== this.spaceId || shown.profileId !== this.profileId) return;
        const space = this.session.state.space(this.page.workspaceId, this.spaceId);
        if (
            !space ||
            space.profileId !== this.profileId ||
            space.isDeleting ||
            SpaceAccess.shared.isLocked(this.session.core, space)
        )
            return;
        return space;
    }

    public get isCurrent(): boolean {
        return this.current !== undefined;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session, page: SettingsSpaceTabContent, shown: () => SpaceState) {
        super(session);
        this.session = session;
        this.page = page;
        this.shown = shown;
        this.profileId = shown().profileId;
        this.spaceId = page.spaceId;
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

    protected override accepted(edit: Intent): Promise<boolean> {
        const { tab, workspaceId, spaceId } = this.page;
        const question = SettingsSpaceTabEdit({ tab, workspaceId, spaceId, profileId: this.profileId, edit });
        return this.resolve(question, (intent) => super.accepted(intent));
    }

    /** Privacy controls follow their own deletion request to completion. */
    public async askRemoval(question: Removal, perform: (intent: Intent) => void): Promise<void> {
        await this.resolve(question, perform);
    }

    /** Ask again on confirmation. A changed or withdrawn question no longer authorizes its edit. */
    private async resolve(
        question: SettingsSpaceTabEdit | Removal,
        perform: (intent: Intent) => Promise<boolean> | void,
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
