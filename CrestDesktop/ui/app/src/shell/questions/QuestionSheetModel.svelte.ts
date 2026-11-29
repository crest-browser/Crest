import type { Attachment } from "svelte/attachments";

import { SpecialKey } from "../../core/SpecialKey";
import { WindowQuestion } from "./WindowQuestion";
import type { WindowQuestions } from "./WindowQuestions.svelte";

/**
 * One question on the window's sheet, as the Mac's alert holds the keyboard
 * while it asks: it takes the focus as it appears, on the button Return
 * should press, which is the confirm button, or Cancel where going ahead is
 * destructive, as the Mac's alerts make Cancel the default then; Tab and
 * Shift-Tab go round its own controls only, and the focus can't leave it
 * by any other way; Escape cancels; and once answered, or put away because
 * the question no longer applies, the focus goes back to what had it. It
 * also follows whether its words wrap, which turns them to read from the
 * leading edge, as a longer alert does.
 */
export class QuestionSheetModel {
    // #region Static Variables

    /** What can take the focus in a sheet. */
    private static readonly focusable = "button, input, select, textarea, [tabindex]:not([tabindex='-1'])";

    /** Each sheet's ids, which its title and message are named by. */
    private static shown = 0;

    // #endregion

    // #region Variables

    private readonly question: WindowQuestion;
    private readonly questions: WindowQuestions;
    private sheet: HTMLElement | null = null;
    private returnsFocusTo: HTMLElement | null = null;

    /** Whether the title or message runs over more than one line. */
    public wraps = $state(false);

    /** The id of the sheet's title, which names it. */
    public readonly titleId: string;

    /** The id of the sheet's message, which describes it. */
    public readonly messageId: string;

    /** Whether the sheet is the window's question now, rather than one going away. */
    public get isAsked(): boolean {
        return this.questions.current === this.question;
    }

    /** The cancel button's title. */
    public get cancelTitle(): string {
        return WindowQuestion.cancelTitle;
    }

    // #endregion

    // #region Constructors

    /** The sheet that asks `question`, answered through the window's `questions`. */
    public constructor(question: WindowQuestion, questions: WindowQuestions) {
        this.question = question;
        this.questions = questions;
        const id = ++QuestionSheetModel.shown;
        this.titleId = `crest-question-${id}-title`;
        this.messageId = `crest-question-${id}-message`;
    }

    // #endregion

    // #region Actions - Answers

    public confirm(): void {
        this.giveFocusBack();
        this.questions.confirm(this.question);
    }

    public cancel(): void {
        this.giveFocusBack();
        this.questions.cancel(this.question);
    }

    // #endregion

    // #region Actions - Focus

    /**
     * Holds the keyboard in `sheet` while it shows: the focus moves to its
     * default button, comes back whenever it would leave, and returns to
     * what had it once the sheet goes.
     */
    public hold(): Attachment<HTMLElement> {
        return (sheet) => this.holdIn(sheet);
    }

    private holdIn(sheet: HTMLElement): () => void {
        this.sheet = sheet;
        const active = document.activeElement;
        this.returnsFocusTo = active instanceof HTMLElement && !sheet.contains(active) ? active : null;
        this.focusDefault();
        const keep = (event: FocusEvent): void => this.keep(event);
        sheet.addEventListener("focusout", keep);
        return () => {
            sheet.removeEventListener("focusout", keep);
            // Put away unanswered, as a question about a Space that went is: the focus it held goes back.
            const now = document.activeElement;
            if (now === null || now === document.body || sheet.contains(now)) this.giveFocusBack();
            this.sheet = null;
        };
    }

    /** Escape cancels; Tab and Shift-Tab go round the sheet's own controls. */
    public press(event: KeyboardEvent): void {
        if (SpecialKey.escape.matches(event)) {
            event.preventDefault();
            event.stopPropagation();
            this.cancel();
            return;
        }
        if (!SpecialKey.tab.matches(event)) return;
        const controls = this.controls();
        if (controls.length === 0) return;
        const at = controls.indexOf(document.activeElement as HTMLElement);
        const step = event.shiftKey ? -1 : 1;
        event.preventDefault();
        controls[(at + step + controls.length) % controls.length].focus();
    }

    /** The default button takes the focus: Cancel where going ahead is destructive, else the confirm button. */
    private focusDefault(): void {
        const button = this.sheet?.querySelector<HTMLElement>(
            this.question.isDestructive ? "[data-answer=cancel]" : "[data-answer=confirm]",
        );
        button?.focus({ preventScroll: true });
    }

    /** The focus leaving the sheet while it asks comes back to the control it left, or the default one. */
    private keep(event: FocusEvent): void {
        const sheet = this.sheet;
        if (!sheet || !this.isAsked) return;
        const next = event.relatedTarget;
        if (next instanceof Node && sheet.contains(next)) return;
        const left = event.target instanceof HTMLElement ? event.target : null;
        queueMicrotask(() => {
            if (!this.isAsked || sheet.contains(document.activeElement)) return;
            if (left?.isConnected) left.focus({ preventScroll: true });
            else this.focusDefault();
        });
    }

    private giveFocusBack(): void {
        const target = this.returnsFocusTo;
        this.returnsFocusTo = null;
        if (target?.isConnected) target.focus({ preventScroll: true });
    }

    private controls(): HTMLElement[] {
        const sheet = this.sheet;
        if (!sheet) return [];
        return [...sheet.querySelectorAll<HTMLElement>(QuestionSheetModel.focusable)].filter(
            (control) => !control.matches(":disabled") && control.getClientRects().length > 0,
        );
    }

    // #endregion

    // #region Actions - Layout

    /** Follows whether the words in `body` wrap while it shows. */
    public measure(): Attachment<HTMLElement> {
        return (body) => this.follow(body);
    }

    private follow(body: HTMLElement): () => void {
        const observer = new ResizeObserver(() => {
            this.wraps = [...body.querySelectorAll(".sheet-title, .sheet-message")].some(
                (line) => QuestionSheetModel.lines(line) > 1,
            );
        });
        observer.observe(body);
        return () => observer.disconnect();
    }

    private static lines(line: Element): number {
        const height = parseFloat(getComputedStyle(line).lineHeight) || 16;
        return Math.round(line.getBoundingClientRect().height / height);
    }

    // #endregion
}
