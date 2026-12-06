import type { ShellFrame, ShellTransport } from "@crest/core-client";

import { WindowFrameState } from "./WindowFrameState";

/** Reveals one window control surface and keeps it available as input passes to Windows. */
export class TitleBarVisibility {
    // #region Static Variables

    private static readonly retreatDelay = 500;

    // #endregion

    // #region Variables

    public hidden = $state(true);

    private readonly selector: string;
    private retreat: ReturnType<typeof setTimeout> | null = null;
    private pointerInside = false;
    private focusInside = false;
    private nativeHold = false;

    // #endregion

    // #region Constructors

    public constructor(selector: string, readShell: () => ShellTransport) {
        this.selector = selector;
        $effect(() => this.followFrame(WindowFrameState.frameOf(readShell())));
        $effect(() => this.followPointer());
    }

    // #endregion

    // #region Actions - Visibility

    /** Follows the pointer across the reveal strip, window controls and sidebar. */
    public move(event: PointerEvent): void {
        const target = event.target;
        this.pointerInside = target instanceof Element && target.closest(this.selector) !== null;
        this.update();
    }

    /** Holds the title bar open while one of its controls has keyboard focus. */
    public focus(event?: FocusEvent): void {
        const target = event?.target;
        this.focusInside = target instanceof Element && target.matches(":focus-visible");
        this.update();
    }

    /** Cancels pending work when the window interface unmounts. */
    public dispose(): void {
        this.cancelRetreat();
    }

    // #endregion

    // #region Mutators

    private followPointer(): () => void {
        const listeners = new AbortController();
        const options = { signal: listeners.signal, capture: true };
        window.addEventListener("pointermove", (event) => this.move(event), options);
        window.addEventListener(
            "pointerout",
            (event) => {
                if (event.relatedTarget === null) this.leave();
            },
            options,
        );
        window.addEventListener("blur", () => this.leave(), options);
        return () => listeners.abort();
    }

    private leave(): void {
        this.pointerInside = false;
        this.update();
    }

    /** Keeps a revealed surface open while Windows handles caption input or a move. */
    private followFrame(frame: ShellFrame): void {
        this.nativeHold =
            !this.hidden && ((frame.active && frame.captionHovered === true) || frame.inMoveSizeLoop === true);
        this.update();
    }

    private update(): void {
        if (this.pointerInside || this.focusInside || this.nativeHold) {
            this.cancelRetreat();
            this.hidden = false;
            return;
        }
        if (this.hidden || this.retreat !== null) return;
        this.retreat = setTimeout(() => {
            this.retreat = null;
            this.hidden = true;
        }, TitleBarVisibility.retreatDelay);
    }

    private cancelRetreat(): void {
        if (this.retreat !== null) clearTimeout(this.retreat);
        this.retreat = null;
    }

    // #endregion
}
