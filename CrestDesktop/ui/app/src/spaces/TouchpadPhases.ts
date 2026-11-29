import type { ShellWheel } from "@crest/core-client";

/** Relays the shell's phased touchpad input to the sidebar swipe. */
export class TouchpadPhases {
    // #region Variables

    /** Whether the shell supplies phased wheel events. */
    public available = false;

    private readonly listeners = new Set<(wheel: ShellWheel) => void>();

    // #endregion

    // #region Actions - Input

    /** Delivers an event in the order the shell provided it. */
    public emit(wheel: ShellWheel): void {
        for (const listener of this.listeners) listener(wheel);
    }

    /** Listens to the shell's touchpad until the returned cleanup is called. */
    public subscribe(listener: (wheel: ShellWheel) => void): () => void {
        this.listeners.add(listener);
        return () => void this.listeners.delete(listener);
    }

    // #endregion
}

/** Phased input from the shell for this window's document. */
export const touchpadPhases = new TouchpadPhases();
