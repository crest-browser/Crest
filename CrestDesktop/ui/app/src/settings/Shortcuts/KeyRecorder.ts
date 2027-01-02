import { untrack } from "svelte";

import type { KeyCombination } from "@crest/contracts";

import { KeyboardKey } from "../../core/KeyboardKey";
import { KeyCapture } from "../../core/KeyCapture.svelte";
import { ShortcutKeys } from "../../core/ShortcutKeys";

// #region Types

/** What becomes of the keys a recorder hears. */
export interface RecordedKeys {
    receive(keys: KeyCombination | null): void;
    /** Backspace or Delete alone, where they clear what the keys are for. */
    clear?(): void;
    end(): void;
}

/** A platform that receives keys ahead of the renderer can take the same wait. */
export type NativeRecorder = (control: HTMLElement, recorded: RecordedKeys) => () => void;

// #endregion

/**
 * Takes the next combination pressed in the window, before its shortcuts and
 * the page can act on it, for as long as it is attached to the control that
 * says it waits. Escape alone ends the wait, as does moving focus elsewhere.
 */
export class KeyRecorder {
    // #region Variables

    private readonly recorded: RecordedKeys;
    private readonly native?: NativeRecorder;

    // #endregion

    // #region Constructors

    public constructor(recorded: RecordedKeys, native?: NativeRecorder) {
        this.native = native;
        this.recorded = recorded;
    }

    // #endregion

    // #region Actions - Keys

    /** Waits for keys on `control`, which takes the keyboard, until the call it answers. */
    public wait(control: HTMLElement): () => void {
        return untrack(() => this.native?.(control, this.recorded) ?? this.listen(control));
    }

    private listen(control: HTMLElement): () => void {
        const release = KeyCapture.shared.begin();
        const listeners = new AbortController();
        const { signal } = listeners;
        control.focus({ preventScroll: true });
        control.addEventListener("focusout", () => queueMicrotask(() => this.leave(signal)), { signal });
        window.addEventListener("keydown", (event) => this.press(event), { signal, capture: true });
        return () => {
            listeners.abort();
            release();
        };
    }

    /**
     * Ends the wait once the keyboard has moved elsewhere. A control that has
     * the keyboard as it goes loses it too, by which time nothing waits.
     */
    private leave(wait: AbortSignal): void {
        if (!wait.aborted) this.recorded.end();
    }

    private press(event: KeyboardEvent): void {
        event.preventDefault();
        event.stopPropagation();
        if (event.repeat) return;
        const isPlain = !event.ctrlKey && !event.altKey && !event.shiftKey && !event.metaKey;
        if (isPlain && KeyboardKey.escape.matches(event)) {
            this.recorded.end();
            return;
        }
        if (isPlain && this.recorded.clear && KeyRecorder.deletes(event)) {
            this.recorded.clear();
            return;
        }
        const keys = ShortcutKeys.pressed(event);
        if (keys) this.recorded.receive(keys);
    }

    private static deletes(event: KeyboardEvent): boolean {
        return KeyboardKey.backspace.matches(event) || KeyboardKey.delete.matches(event);
    }

    // #endregion
}
