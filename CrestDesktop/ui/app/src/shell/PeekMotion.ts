import type { TransitionConfig } from "svelte/transition";

import { motion, SpringMotion } from "@crest/design";

import type { Presence } from "../animation/Presence";
import { Timed } from "../animation/Timed";
import type { WindowAppearance } from "../appearance/WindowAppearance.svelte";
import type { PeekExit } from "./WindowPeek.svelte";

/** The Peek card and scrim's transitions, sampled as the Mac's BrowserTransientMotion samples its spring. */
export class PeekMotion {
    // #region Static Variables

    private static readonly frameInterval = 1000 / 120;

    // #endregion

    // #region Variables

    private readonly appearance: WindowAppearance;
    private readonly animations: WeakMap<Element, Animation>;

    /** Svelte's transition for the card appearing over its source page. */
    public readonly enter: (node: Element) => TransitionConfig;

    /** Svelte's transition for the card returning to its source page. */
    public readonly leave: (node: Element, exit?: PeekExit) => TransitionConfig;

    /** The scrim arriving behind the card. */
    public get scrimEntrance(): Parameters<typeof Presence.transition>[1] {
        return { pose: { opacity: 0 }, timing: this.snaps() ? { duration: 0 } : motion.floatingPane };
    }

    // #endregion

    // #region Constructors

    /** Uses the window's appearance preferences to time Peek's spring. */
    public constructor(appearance: WindowAppearance) {
        this.appearance = appearance;
        this.animations = new WeakMap();
        this.enter = (node): TransitionConfig => this.move(node, false);
        this.leave = (node, exit): TransitionConfig => this.move(node, true, exit);
    }

    // #endregion

    // #region Actions - Moving

    /** The scrim follows the card's pickup when it returns to the page. */
    public scrimExit(exit?: PeekExit): Parameters<typeof Presence.transition>[1] {
        const timing =
            (exit?.animates ?? true) && !this.snaps()
                ? { ...motion.floatingPane, delay: (exit?.pickup ?? 0) / 1000 }
                : { duration: 0 };
        return { pose: { opacity: 0 }, timing };
    }

    private snaps(): boolean {
        return Timed.reducesMotion() || this.appearance.current.peekOpenLength === 0;
    }

    private move(node: Element, returning: boolean, exit?: PeekExit): TransitionConfig {
        const style = getComputedStyle(node);
        const from = returning ? (style.transform ? new DOMMatrixReadOnly(style.transform).a : 1) : 0.08;
        const opacity = Number(style.opacity);
        this.animations.get(node)?.cancel();
        this.animations.delete(node);
        if (exit?.animates === false || this.snaps()) return { duration: 0 };
        const length = this.appearance.current.peekOpenLength;
        const duration = length * 2;
        const delay = returning ? (exit?.pickup ?? 0) : PeekMotion.frameInterval / 2;
        const spring = SpringMotion.curve({ type: "spring", visualDuration: length / 1000, bounce: 0.16 });
        const to = returning ? 0.005 : 1;
        const count = Math.ceil(duration / PeekMotion.frameInterval);
        const frames = Array.from({ length: count + 1 }, (_, index) => {
            const elapsed = (duration * index) / count;
            const scale = index === count ? to : Math.max(0.001, from + (to - from) * spring.position(elapsed / 1000));
            return {
                transform: `scale(${scale})`,
                opacity: returning ? Math.max(0, 1 - elapsed / (length * 0.92)) * opacity : 1,
            };
        });
        const animation = node.animate(frames, { duration, delay, fill: "both" });
        this.animations.set(node, animation);
        if (!returning) animation.onfinish = () => animation.cancel();
        return { duration, delay };
    }

    // #endregion
}
