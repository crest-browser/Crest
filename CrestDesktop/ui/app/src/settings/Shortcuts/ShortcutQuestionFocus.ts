import { KeyboardKey } from "../../core/KeyboardKey";
import type { ShortcutsModel } from "./ShortcutsModel.svelte";

/**
 * Holds the keyboard on a row's question while it is asked, on the way out
 * that changes nothing, with Escape as that way too, and gives it back to the
 * control it was asked from.
 */
export class ShortcutQuestionFocus {
    // #region Variables

    private readonly model: ShortcutsModel;

    // #endregion

    // #region Constructors

    public constructor(model: ShortcutsModel) {
        this.model = model;
    }

    // #endregion

    // #region Actions - Focus

    /** Holds the keyboard on the first button of `question`, until the call it answers. */
    public hold(question: HTMLElement): () => void {
        const listeners = new AbortController();
        const { signal } = listeners;
        const asker = document.activeElement;
        question.querySelector("button")?.focus({ preventScroll: true });
        window.addEventListener("keydown", (event) => this.press(event), { signal, capture: true });
        // The question fades as it goes, and the row under it takes presses again by the end of this turn.
        question.parentElement?.addEventListener(
            "outrostart",
            () => {
                listeners.abort();
                queueMicrotask(() => ShortcutQuestionFocus.giveBack(question, asker));
            },
            { signal },
        );
        return () => listeners.abort();
    }

    private press(event: KeyboardEvent): void {
        if (!KeyboardKey.escape.matches(event)) return;
        event.preventDefault();
        event.stopPropagation();
        this.model.cancelQuestion();
    }

    /** Gives the keyboard back to `asker`, unless something else has taken it, such as the row waiting for other keys. */
    private static giveBack(question: HTMLElement, asker: Element | null): void {
        const holder = document.activeElement;
        const isHeld = holder === document.body || question.contains(holder);
        if (isHeld && asker instanceof HTMLElement) asker.focus({ preventScroll: true });
    }

    // #endregion
}
