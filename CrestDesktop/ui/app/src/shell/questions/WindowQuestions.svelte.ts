import type { Session } from "../../boot";
import type { WindowQuestion } from "./WindowQuestion";

/**
 * The window's questions, as the Mac's window presents one alert at a time:
 * whatever asks hands this its question, the window's one question sheet
 * (`QuestionSheets.svelte`) shows it over the window's cards, and the
 * person's answer goes back to the question. A question asked while another
 * shows takes its place. Each window is its own document, so each keeps one,
 * which anything holding the window's session finds.
 */
export class WindowQuestions {
    // #region Static Variables

    /** Each window's questions, by the session it is open over. */
    private static readonly windows = new WeakMap<Session, WindowQuestions>();

    // #endregion

    // #region Variables

    private asked = $state.raw<WindowQuestion | null>(null);

    /** The question the sheet shows, or null while none waits or the one asked no longer applies. */
    public get current(): WindowQuestion | null {
        const asked = this.asked;
        return asked && !asked.isMoot ? asked : null;
    }

    // #endregion

    // #region Constructors

    /** The questions of the window open over `session`. */
    public constructor(session: Session) {
        WindowQuestions.windows.set(session, this);
    }

    // #endregion

    // #region Actions - Lookup

    /** The questions of the window `session` is open over, once that window is built. */
    public static of(session: Session): WindowQuestions | undefined {
        return WindowQuestions.windows.get(session);
    }

    // #endregion

    // #region Actions - Asking

    /** Shows `question`, in place of any question showing. */
    public ask(question: WindowQuestion): void {
        this.asked = question;
    }

    /** The person confirmed `question`: the sheet goes, and the question does what it asked. */
    public confirm(question: WindowQuestion): void {
        if (this.asked !== question) return;
        this.asked = null;
        question.confirm();
    }

    /** The person cancelled `question`: the sheet goes. */
    public cancel(question: WindowQuestion): void {
        if (this.asked !== question) return;
        this.asked = null;
        question.cancel();
    }

    // #endregion
}
