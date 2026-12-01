import {
    AnswerQuitWithDownloads,
    AnswerWindowPrompt,
    AppPreferenceOwnerOf,
    AppPreferenceSwitch,
    type QuitWithDownloadsAsked,
    SetAppPreferenceSwitch,
} from "@crest/contracts";

import type { Session } from "../../Session";
import { QuitConfirmation } from "./QuitConfirmation.svelte";
import type { QuitQuestion } from "./QuitQuestion";
import { QuitWithDownloads } from "./QuitWithDownloads";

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
    /** Settles the confirmation that shows, with whether Crest quits. */
    private confirming: ((quits: boolean) => void) | null = null;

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

    // #region Actions - Confirming

    /** Asks "Quit Crest?", answering whether the person chose to quit. */
    public confirm(): Promise<boolean> {
        this.confirming?.(false);
        return new Promise((resolve) => {
            this.confirming = resolve;
            this.asked = new QuitConfirmation(this);
        });
    }

    /**
     * The person answered `question`: Crest quits when `quits`, and stops
     * asking from now on when `stopsAsking`, as Don't Ask Again does.
     */
    public async confirmed(question: QuitConfirmation, quits: boolean, stopsAsking: boolean): Promise<void> {
        if (this.asked !== question) return;
        this.asked = null;
        const confirming = this.confirming;
        this.confirming = null;
        if (stopsAsking) await this.stopConfirming().catch((error: unknown) => console.error(error));
        confirming?.(quits);
    }

    private async stopConfirming(): Promise<void> {
        const { core, workspaceId } = this.session;
        const owner = await core.query(AppPreferenceOwnerOf({ workspaceId }));
        await core.sendQuietly(
            SetAppPreferenceSwitch({ workspaceId: owner, choice: AppPreferenceSwitch.confirmsQuit, isOn: false }),
        );
    }

    // #endregion

    // #region Actions - Downloads

    /** Asks the question the core asked about the downloads in progress, `asked`. */
    public askDownloads(asked: QuitWithDownloadsAsked): void {
        this.asked = new QuitWithDownloads(this, asked);
    }

    /** The person answered `question`, which the core hears from this window. */
    public answerDownloads(question: QuitWithDownloads, quits: boolean): void {
        if (this.asked !== question) return;
        this.asked = null;
        const { core, windowId } = this.session;
        const answer = AnswerQuitWithDownloads({ promptId: question.asked.promptId, quits });
        void core.sendQuietly(AnswerWindowPrompt({ windowId, answer }));
    }

    /** The core settled the prompt `promptId` names, which puts its question away. */
    public settle(promptId: string): void {
        if (this.asked?.isSettledBy(promptId)) this.asked = null;
    }

    // #endregion
}
