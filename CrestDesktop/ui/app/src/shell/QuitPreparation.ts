import {
    ChangeResponder,
    type CloseReady,
    messageOfRejection,
    PrepareToQuit,
    type PromptSettled,
    type QuitWithDownloadsAsked,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../Session";
import { WindowNotices } from "../WindowNotices";
import type { QuitQuestions } from "./prompts/QuitQuestions.svelte";

/**
 * One quit the core prepares, as the Mac's `BrowserQuitPreparation` asks it
 * (`PrepareToQuit`): every page that asks before it leaves asks, in its own
 * window, then the person is asked here about the downloads still in
 * progress, and the core answers whether Crest may quit (`CloseReady`). A
 * quit the core refuses, as while a Space's data is being erased, says why.
 */
export class QuitPreparation extends ChangeResponder {
    // #region Variables

    private readonly requestId = crypto.randomUUID();
    private readonly questions: QuitQuestions;

    /** Whether the core allows Crest to quit, once it has answered; null until then. */
    private allowed: boolean | null = null;

    // #endregion

    // #region Constructors

    private constructor(questions: QuitQuestions) {
        super();
        this.questions = questions;
    }

    // #endregion

    // #region Actions - Preparing

    /** Asks the core of `session` whether Crest may quit, asking the person through `questions`. */
    public static async prepare(session: Session, questions: QuitQuestions): Promise<boolean> {
        const { core } = session;
        const preparation = new QuitPreparation(questions);
        // The answer can come with the intent's own changes, or later as pages
        // and the person answer, so the window listens before it asks.
        let stop = (): void => undefined;
        const answer = new Promise<boolean>((resolve) => {
            stop = core.state.subscribe((changes) => {
                for (const change of changes) preparation.respond(change);
                if (preparation.allowed !== null) resolve(preparation.allowed);
            });
        });
        try {
            await core.send(PrepareToQuit({ requestId: preparation.requestId }));
            return await answer;
        } catch (error) {
            if (!(error instanceof CoreRejection)) throw error;
            const reason = messageOfRejection(error.rejection);
            if (reason) WindowNotices.shared.postFailure(reason);
            return false;
        } finally {
            stop();
        }
    }

    // #endregion

    // #region Actions - Answers

    public override quitWithDownloadsAsked(change: QuitWithDownloadsAsked): void {
        if (change.requestId === this.requestId) this.questions.askDownloads(change);
    }

    public override promptSettled(change: PromptSettled): void {
        this.questions.settle(change.promptId);
    }

    public override closeReady(change: CloseReady): void {
        if (change.requestId === this.requestId) this.allowed = change.allowed;
    }

    // #endregion
}
