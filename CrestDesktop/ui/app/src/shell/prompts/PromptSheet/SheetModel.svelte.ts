import type { Attachment } from "svelte/attachments";

import { SpecialKey } from "../../../core/SpecialKey";

// #region Types

/** What a sheet's buttons and Escape do, as the view that shows it passes them. */
export interface SheetActions {
    readonly onPrimary: () => void;
    readonly onSecondary: (() => void) | undefined;
    readonly onEscape: () => void;
}

// #endregion

/**
 * A dialog sheet's behaviour, as the Mac's alert sheet holds the keyboard
 * (`Sheet.svelte`): it takes the focus as it appears, on its field marked to
 * take it, its text selected, or else on its primary button, and gives it
 * back once it goes unless something else has taken it since; Enter answers
 * with the primary button, Escape as `onEscape` says, and Tab goes round the
 * sheet's own controls; and it follows whether its title or message wraps,
 * which turns them to read from the leading edge, as a longer alert does.
 */
export class SheetModel {
    // #region Static Variables

    /** What can take the focus in a sheet. */
    private static readonly focusable = "input, textarea, select, button, [tabindex]:not([tabindex='-1'])";

    // #endregion

    // #region Variables

    private readonly actions: SheetActions;
    private form: HTMLFormElement | null;

    /** Whether the title or message runs over more than one line. */
    public wraps = $state(false);

    // #endregion

    // #region Constructors

    /** The sheet whose buttons and Escape do what `actions` says. */
    public constructor(actions: SheetActions) {
        this.actions = actions;
        this.form = null;
    }

    // #endregion

    // #region Actions - Focus

    /** Holds the keyboard in the sheet's form while it shows. */
    public hold(): Attachment<HTMLFormElement> {
        return (form) => this.holdIn(form);
    }

    private holdIn(form: HTMLFormElement): () => void {
        this.form = form;
        const previous = document.activeElement;
        const target =
            form.querySelector<HTMLElement>("[data-autofocus]") ??
            form.querySelector<HTMLElement>("button[type=submit]");
        target?.focus();
        if (target instanceof HTMLInputElement) target.select();
        return () => {
            this.form = null;
            const active = document.activeElement;
            if (active && active !== document.body && !form.contains(active)) return;
            if (previous instanceof HTMLElement && previous.isConnected) previous.focus();
        };
    }

    // #endregion

    // #region Actions - Answers

    /** The primary button, or Enter in a field, answers. */
    public submit(event: SubmitEvent): void {
        event.preventDefault();
        this.actions.onPrimary();
    }

    /** The second button answers as `onSecondary` says, or else as Escape does. */
    public second(): void {
        (this.actions.onSecondary ?? this.actions.onEscape)();
    }

    /** Escape answers as `onEscape` says, and Tab goes round the sheet's own controls. */
    public press(event: KeyboardEvent): void {
        if (SpecialKey.escape.matches(event)) {
            event.preventDefault();
            this.actions.onEscape();
            return;
        }
        const form = this.form;
        if (!form || !SpecialKey.tab.matches(event)) return;
        const controls = [...form.querySelectorAll<HTMLElement>(SheetModel.focusable)].filter(
            (control) => !control.matches(":disabled") && control.getClientRects().length > 0,
        );
        if (controls.length === 0) return;
        const first = controls[0];
        const last = controls[controls.length - 1];
        const at = document.activeElement;
        const leaves = event.shiftKey ? at === first || !form.contains(at) : at === last || !form.contains(at);
        if (!leaves) return;
        event.preventDefault();
        (event.shiftKey ? last : first).focus();
    }

    // #endregion

    // #region Actions - Layout

    /** Follows whether the words in `body` wrap while it shows. */
    public measure(): Attachment<HTMLElement> {
        return (body) => {
            const observer = new ResizeObserver(() => {
                this.wraps = [...body.querySelectorAll(".sheet-title, .sheet-message")].some(
                    (line) => SheetModel.lines(line) > 1,
                );
            });
            observer.observe(body);
            return () => observer.disconnect();
        };
    }

    private static lines(line: Element): number {
        const height = parseFloat(getComputedStyle(line).lineHeight) || 16;
        return Math.round(line.getBoundingClientRect().height / height);
    }

    // #endregion
}
