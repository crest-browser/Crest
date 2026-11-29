import type { QuestionDetail } from "./QuestionDetail";

// #region Types

/** What a question says: the words of the core's `SettingsConfirmedCommit`, or the interface's own. */
export interface QuestionWording {
    readonly title: string;
    readonly message: string;
    /** The title of the button that goes ahead. */
    readonly confirmTitle: string;
    /** Whether going ahead deletes or clears, which the Mac's alert draws in red and answers Return with Cancel. */
    readonly isDestructive: boolean;
}

// #endregion

/**
 * A yes-or-no question the window asks before it goes on, as the Mac's
 * alerts ask one: its title, message and confirm button, whether going ahead
 * is destructive, and what confirming does, which each kind of question
 * says for itself. The window shows one at a time on its question sheet
 * (`WindowQuestions`). A question that needs more than its words, such as
 * the deletion's choice of the Sub-Space that keeps the group, adds a
 * detail the sheet draws under the message.
 */
export abstract class WindowQuestion {
    // #region Static Variables

    /** The button that puts the question away and does nothing. */
    public static readonly cancelTitle = "Cancel";

    // #endregion

    // #region Variables

    public readonly title: string;
    public readonly message: string;
    public readonly confirmTitle: string;
    public readonly isDestructive: boolean;

    /** What the sheet draws under the message, where the question needs more than its words. */
    public get detail(): QuestionDetail | null {
        return null;
    }

    /** Whether the question no longer applies, as one about a Space that has gone: the sheet puts it away unanswered. */
    public get isMoot(): boolean {
        return false;
    }

    // #endregion

    // #region Constructors

    protected constructor(wording: QuestionWording) {
        this.title = wording.title;
        this.message = wording.message;
        this.confirmTitle = wording.confirmTitle;
        this.isDestructive = wording.isDestructive;
    }

    // #endregion

    // #region Abstract Methods

    /** Does what the person confirmed, once the sheet has begun to go. */
    public abstract confirm(): void;

    // #endregion

    // #region Actions - Answers

    /** The person cancelled: most questions then do nothing. */
    public cancel(): void {}

    // #endregion
}
