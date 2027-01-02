import {
    CancelQuitPreparation,
    ChangeResponder,
    type CloseReady,
    ConfirmQuit,
    messageOfRejection,
    PrepareToQuit,
    type PromptSettled,
    type QuitConfirmationAsked,
    type QuitWithDownloadsAsked,
} from "@crest/contracts";
import { CoreRejection, type CrestCore, type ShellTransport } from "@crest/core-client";

import type { Session } from "../Session";
import { WindowNotices } from "../WindowNotices";
import type { QuitQuestions } from "./prompts/QuitQuestions.svelte";

/**
 * The core asks for confirmation where the person chose it, then asks
 * pages in their own windows and about downloads here. Each request ends
 * with `CloseReady`. A quit the core refuses, as while a Space's data is
 * being erased, says why.
 */
export class QuitPreparation extends ChangeResponder {
    // #region Variables

    private readonly requestId: string;
    private readonly questions: QuitQuestions | null;

    /** Whether the core allows Crest to quit, once it has answered; null until then. */
    private allowed: boolean | null = null;

    // #endregion

    // #region Constructors

    private constructor(requestId: string, questions: QuitQuestions | null) {
        super();
        this.requestId = requestId;
        this.questions = questions;
    }

    // #endregion

    // #region Actions - Preparing

    /** Asks the core of `session` whether Crest may quit, asking the person through `questions`. */
    public static async prepare(session: Session, questions: QuitQuestions): Promise<boolean> {
        // Using the window's identity lets a reloaded interface cancel its interrupted quit.
        const { core, windowId: requestId, workspaceId } = session;
        const confirmation = new QuitPreparation(requestId, questions);
        if (!(await confirmation.ask(core, ConfirmQuit({ requestId, workspaceId })))) return false;
        return new QuitPreparation(requestId, questions).ask(core, PrepareToQuit({ requestId }));
    }

    private async ask(core: CrestCore, request: ConfirmQuit | PrepareToQuit): Promise<boolean> {
        // The answer can come with the intent's own changes, or later as pages
        // and the person answer, so the window listens before it asks.
        let stop = (): void => undefined;
        const answer = new Promise<boolean>((resolve) => {
            stop = core.state.subscribe((changes) => {
                for (const change of changes) this.respond(change);
                if (this.allowed !== null) resolve(this.allowed);
            });
        });
        try {
            await core.send(request);
            return await answer;
        } catch (error) {
            if (!(error instanceof CoreRejection)) throw error;
            this.allowed = false;
            const reason = messageOfRejection(error.rejection);
            if (reason) WindowNotices.shared.postFailure(reason);
            return false;
        } finally {
            stop();
            if (this.allowed === null)
                void core.send(CancelQuitPreparation({ requestId: this.requestId })).catch(() => undefined);
        }
    }

    /** A reloaded interface no longer has the decision that held its own native close. */
    public static async cancelInterrupted(core: CrestCore, shell: ShellTransport, windowId: string): Promise<void> {
        const previous = new QuitPreparation(windowId, null);
        for (const change of await core.send(CancelQuitPreparation({ requestId: windowId }))) previous.respond(change);
        if (previous.allowed === false) await shell.cancelClose();
    }

    // #endregion

    // #region Actions - Answers

    public override quitConfirmationAsked(change: QuitConfirmationAsked): void {
        if (change.requestId === this.requestId) this.questions?.askConfirmation(change);
    }

    public override quitWithDownloadsAsked(change: QuitWithDownloadsAsked): void {
        if (change.requestId === this.requestId) this.questions?.askDownloads(change);
    }

    public override promptSettled(change: PromptSettled): void {
        this.questions?.settle(change.promptId);
    }

    public override closeReady(change: CloseReady): void {
        if (change.requestId === this.requestId) this.allowed = change.allowed;
    }

    // #endregion
}
