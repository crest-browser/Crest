import { motion as tokens } from "@crest/design";

import { Timed } from "../animation/Timed";
import { SpecialKey } from "../core/SpecialKey";

/**
 * Animates a small chrome button's press depression: shrinks to `scale(0.9)` on
 * `tokens.press` while held by the primary pointer or Return, and grows back to
 * `scale(1)` from its current transform when released or blurred.
 */
export class ChromeButtonPress {
    // #region Static Variables

    private static readonly noneTransforms = new Set(["none"]);

    // #endregion

    // #region Variables

    private pressing: Animation | null;
    private pressed: boolean;

    // #endregion

    // #region Constructors

    /** Creates an idle press controller for one chrome button. */
    public constructor() {
        this.pressing = null;
        this.pressed = false;
    }

    // #endregion

    // #region Actions - Press

    /** Begins a primary-button pointer press and tracks release across the window. */
    public pointerDown(event: PointerEvent & { currentTarget: HTMLButtonElement }, disabled: boolean): void {
        if (disabled || !event.isPrimary || event.button !== 0) return;
        const button = event.currentTarget;
        this.press(button, true);
        const release = (): void => {
            removeEventListener("pointerup", release);
            removeEventListener("pointercancel", release);
            this.press(button, false);
        };
        addEventListener("pointerup", release);
        addEventListener("pointercancel", release);
    }

    /** Depresses the button when Return is pressed while enabled. */
    public keyDown(event: KeyboardEvent & { currentTarget: HTMLButtonElement }, disabled: boolean): void {
        if (SpecialKey.returnKey.matches(event) && !disabled) this.press(event.currentTarget, true);
    }

    /** Releases the button when Return is released. */
    public keyUp(event: KeyboardEvent & { currentTarget: HTMLButtonElement }): void {
        if (SpecialKey.returnKey.matches(event)) this.press(event.currentTarget, false);
    }

    /** Releases any active press state when focus leaves the button. */
    public focusOut(event: FocusEvent & { currentTarget: HTMLButtonElement }): void {
        this.press(event.currentTarget, false);
    }

    private press(button: HTMLButtonElement, down: boolean): void {
        if (this.pressed === down) return;
        this.pressed = down;
        const { duration, css } = Timed.of(tokens.press);
        const from = getComputedStyle(button).transform;
        this.pressing?.cancel();
        this.pressing = button.animate(
            [
                { transform: ChromeButtonPress.noneTransforms.has(from) ? "scale(1)" : from },
                { transform: down ? "scale(0.9)" : "scale(1)" },
            ],
            { duration, easing: css, fill: down ? "forwards" : "none" },
        );
    }

    // #endregion
}
