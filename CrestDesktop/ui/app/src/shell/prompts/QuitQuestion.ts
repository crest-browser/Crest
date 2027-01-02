import { ChoiceQuestion } from "../questions/ChoiceQuestion";
import type { QuitQuestions } from "./QuitQuestions.svelte";

/**
 * A question quitting asks in the window that quits, as the Mac's
 * `BrowserMacQuit` and `BrowserDialogPresenter` ask theirs: whether to quit,
 * and whether to quit with downloads in progress. Each answers whether
 * Crest quits.
 */
export abstract class QuitQuestion extends ChoiceQuestion {
    // #region Variables

    protected readonly questions: QuitQuestions;
    public readonly promptId: string;
    public readonly paragraphs: readonly string[] = [];

    /** The question itself, which no other question is. */
    public get key(): object {
        return this;
    }

    // #endregion

    // #region Constructors

    protected constructor(questions: QuitQuestions, promptId: string) {
        super();
        this.questions = questions;
        this.promptId = promptId;
    }

    // #endregion

    // #region Abstract Methods

    /** The person answered: Crest quits when `quits`. */
    public abstract answer(quits: boolean): void;

    // #endregion
}
