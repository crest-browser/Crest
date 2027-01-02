import {
    AnswerWindowPrompt,
    messageOfRejection,
    type PromptIntent,
    type QuitConfirmationAsked,
    type QuitWithDownloadsAsked,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../../Session";
import { WindowNotices } from "../../WindowNotices";
import { QuitConfirmation } from "./QuitConfirmation.svelte";
import type { QuitQuestion } from "./QuitQuestion";
import { QuitWithDownloads } from "./QuitWithDownloads";
import { SettledQuitQuestion } from "./SettledQuitQuestion";

/**
 * The questions quitting asks in the window that quits, which the window's
 * sheet shows before any other, as the Mac's `BrowserMacQuit` asks "Quit
 * Crest?" over the window in front and `BrowserQuitPreparation` asks about
 * downloads in progress there: one at a time, each answered once.
 */
export class QuitQuestions {
    // #region Variables

    private readonly session: Session;
    private asked = $state.raw<QuitQuestion | null>(null);
    private answering: QuitQuestion | null = null;

    /** The question the window's sheet asks for quitting now, or null. */
    public get sheet(): QuitQuestion | null {
        return this.asked;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
    }

    // #endregion

    // #region Actions - Questions

    public askConfirmation(asked: QuitConfirmationAsked): void {
        this.asked = new QuitConfirmation(this, asked);
    }

    public askDownloads(asked: QuitWithDownloadsAsked): void {
        this.asked = new QuitWithDownloads(this, asked);
    }

    /** The person answered `question`, which the core hears from this window. */
    public async answer(question: QuitQuestion, answer: PromptIntent): Promise<void> {
        if (this.asked !== question || this.answering === question) return;
        this.answering = question;
        const { core, windowId } = this.session;
        try {
            await core.send(AnswerWindowPrompt({ windowId, answer }));
            this.settle(answer.promptId);
        } catch (error) {
            if (error instanceof CoreRejection) {
                if (new SettledQuitQuestion().respond(error.rejection)) this.settle(answer.promptId);
                else {
                    const message = messageOfRejection(error.rejection);
                    if (message) WindowNotices.shared.postFailure(message);
                }
            } else console.error(error);
        } finally {
            if (this.answering === question) this.answering = null;
        }
    }

    /** The core settled the prompt `promptId` names, which puts its question away. */
    public settle(promptId: string): void {
        if (this.asked?.promptId === promptId) this.asked = null;
    }

    // #endregion
}
