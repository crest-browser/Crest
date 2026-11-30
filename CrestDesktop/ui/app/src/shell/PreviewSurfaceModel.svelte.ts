import type { Snippet } from "svelte";
import { innerHeight, innerWidth } from "svelte/reactivity/window";

import { entranceScale, motion } from "@crest/design";

import type { Presence } from "../animation/Presence";
import { PresentationPickup } from "../animation/PresentationPickup";
import { Timed } from "../animation/Timed";
import type { WindowAppearance } from "../appearance/WindowAppearance.svelte";
import type { PreviewState } from "./PreviewState.svelte";

// #region Types

/** The preview and row geometry a card rests against. */
export interface PreviewSurfaceProps {
    readonly appearance: WindowAppearance;
    readonly state: PreviewState;
    readonly row: DOMRect;
    readonly edge: number;
    readonly parent?: PreviewState;
    readonly children: Snippet;
}

// #endregion

/** Places a preview beside its row and grows it from that edge, as BrowserTabPreviewCardSlot does. */
export class PreviewSurfaceModel {
    // #region Variables

    private readonly slot: PreviewSurfaceProps;

    /** The preview element the pointer aims toward. */
    public element: HTMLDivElement | undefined;

    /** The measured height once the preview is laid out. */
    public height: number;

    /** The horizontal window coordinate of the preview's near edge. */
    public readonly left: number;

    /** The vertical window coordinate of the preview's top edge. */
    public readonly top: number;

    /** The point nearest the center of the row, in the preview's coordinates. */
    public readonly origin: string;

    /** The entrance pose and timing when the preview appears. */
    public get entrance(): Parameters<typeof Presence.transition>[1] {
        return {
            pose: { opacity: 0, scale: entranceScale },
            timing: Timed.reducesMotion()
                ? motion.hover
                : { ...motion.tabPreview, delay: PresentationPickup.tabPreview / 1000 },
        };
    }

    /** The exit pose and timing when the preview goes away. */
    public get exit(): Parameters<typeof Presence.transition>[1] {
        return {
            pose: { opacity: 0 },
            timing: { ...motion.hover, delay: Timed.reducesMotion() ? 0 : PresentationPickup.pointer / 1000 },
        };
    }

    // #endregion

    // #region Constructors

    /** Measures the preview and registers it as a target for the pointer. */
    public constructor(slot: PreviewSurfaceProps) {
        this.slot = slot;
        this.element = $state<HTMLDivElement>();
        this.height = $state(220);
        this.left = $derived(
            Math.max(
                8,
                Math.min(
                    this.slot.appearance.current.sidebarOnRight ? this.slot.edge - 288 : this.slot.edge + 8,
                    (innerWidth.current ?? 0) - 288,
                ),
            ),
        );
        this.top = $derived(Math.max(8, Math.min(this.slot.row.top - 6, (innerHeight.current ?? 0) - this.height - 8)));
        this.origin = $derived(
            `${this.slot.appearance.current.sidebarOnRight ? "100%" : "0%"} ${this.slot.row.top + this.slot.row.height / 2 - this.top}px`,
        );
        $effect(() => {
            const card = this.element;
            this.slot.state.card = card;
            return () => {
                if (this.slot.state.card === card) this.slot.state.card = undefined;
            };
        });
    }

    // #endregion

    // #region Actions - Pointer

    /** Keeps the card and its parent open while the pointer arrives. */
    public enter(): void {
        this.slot.parent?.enterCard();
        this.slot.state.enterCard();
    }

    /** Lets the card and its parent dismiss after the pointer leaves. */
    public leave(): void {
        this.slot.state.leaveCard();
        this.slot.parent?.leaveCard();
    }

    // #endregion
}
