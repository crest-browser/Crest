import type { Attachment } from "svelte/attachments";

import { SpecialKey } from "../../core/SpecialKey";
import type { QuestionButton } from "./QuestionButton";
import type { SheetQuestion } from "./SheetQuestion";
import { WindowQuestion } from "./WindowQuestion";
import type { WindowQuestions } from "./WindowQuestions.svelte";

/**
 * One question on the window's sheet, as the Mac's alert holds the keyboard
 * while it asks: it takes the focus as it appears, where the question says
 * (`SheetQuestion.focusTarget`); Tab and Shift-Tab go round its own controls
 * only, and the focus can't leave it by any other way; Escape and Return
 * press what the question says they press, and a key that would press the
 * default button does nothing until the sheet has shown for the arming delay,
 * so a key meant for the page doesn't answer a question that just came;
 * and once answered, or put away because the question no longer applies,
 * the focus goes back to what had it. It also follows whether its words
 * wrap, which turns them to read from the leading edge, as a longer alert
 * does.
 */
export class QuestionSheetModel {
    // #region Static Variables

    /** What can take the focus in a sheet. */
    private static readonly focusable = "button, input, select, textarea, [tabindex]:not([tabindex='-1'])";

    /** Each sheet's ids, which its title and message are named by. */
    private static shown = 0;

    /**
     * How long, in milliseconds, a sheet shows before a key may press its
     * default button: the delay Windows' install review has always had
     * before Add Extension takes a press, which design decision 1 keeps for
     * every question the core lists.
     */
    private static readonly armingDelay = 500;

    // #endregion

    // #region Variables

    private readonly first: SheetQuestion;
    private readonly questions: WindowQuestions;
    private sheet: HTMLElement | null = null;
    private returnsFocusTo: HTMLElement | null = null;
    /** When, on the clock of `performance.now()`, a key may press the default button. */
    private armsAt = Number.POSITIVE_INFINITY;

    /** Whether the title or message runs over more than one line. */
    public wraps = $state(false);

    /** The id of the sheet's title, which names it. */
    public readonly titleId: string;

    /** The id of the sheet's message, which describes it. */
    public readonly messageId: string;

    /** Whether the sheet is the window's question now, rather than one going away. */
    public get isAsked(): boolean {
        return this.questions.current?.key === this.first.key;
    }

    /** The question as the window words it now, or as it was asked once it is going away. */
    private get question(): SheetQuestion {
        const current = this.questions.current;
        return current && current.key === this.first.key ? current : this.first;
    }

    /** The cancel button's title. */
    public get cancelTitle(): string {
        return WindowQuestion.cancelTitle;
    }

    // #endregion

    // #region Constructors

    /** The sheet that asks `question`, answered through the window's `questions`. */
    public constructor(question: SheetQuestion, questions: WindowQuestions) {
        this.first = question;
        this.questions = questions;
        const id = ++QuestionSheetModel.shown;
        this.titleId = `crest-question-${id}-title`;
        this.messageId = `crest-question-${id}-message`;
    }

    // #endregion

    // #region Actions - Answers

    public confirm(): void {
        this.giveFocusBack();
        this.questions.confirm(this.first);
    }

    public cancel(): void {
        this.giveFocusBack();
        this.questions.cancel(this.first);
    }

    /** The person pressed `button`: the focus goes back, and the button does what it says. */
    public answer(button: QuestionButton): void {
        if (!this.isAsked) return;
        this.giveFocusBack();
        button.press();
    }

    /** A key pressed `button`, which the default button takes only once the sheet is armed. */
    public answerFromKey(button: QuestionButton): void {
        if (button.isDefault && performance.now() < this.armsAt) return;
        this.answer(button);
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
        this.armsAt = performance.now() + QuestionSheetModel.armingDelay;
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

    /** Escape and Return answer as the question says; Tab and Shift-Tab go round the sheet's own controls. */
    public press(event: KeyboardEvent): void {
        if (SpecialKey.escape.matches(event)) {
            event.preventDefault();
            event.stopPropagation();
            this.question.answerEscape(this);
            return;
        }
        if (SpecialKey.returnKey.matches(event)) {
            this.question.answerReturn(this, event);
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

    /** The control the question starts on takes the focus, its text selected, or else the sheet itself. */
    private focusDefault(): void {
        const sheet = this.sheet;
        if (!sheet) return;
        const target = this.question.focusTarget(sheet) ?? sheet;
        target.focus({ preventScroll: true });
        if (target instanceof HTMLInputElement) target.select();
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
