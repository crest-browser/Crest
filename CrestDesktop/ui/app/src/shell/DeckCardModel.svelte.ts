import { untrack } from "svelte";

import { motion as tokens } from "@crest/design";

import { reducesMotion, timed, transitionStyle } from "../motion";

/** Reactive inputs describing one card in a Split View header's stacked deck. */
export interface DeckCardSource {
    readonly focused: boolean;
    readonly focusedId: string | null;
    readonly size: number;
}

/**
 * Animates a Split View deck icon's focus hop (up a fifth of its size and back)
 * and provides the collection-spring transform transition for the card.
 */
export class DeckCardModel {
    // #region Static Variables

    private static readonly hopTiming = { duration: 0.22, ease: "easeInOut" } as const;
    private static readonly hopShare = 0.18;

    // #endregion

    // #region Variables

    private readonly source: DeckCardSource;
    private first: boolean;

    /** The inner face element that hops when this card receives focus. */
    public face: HTMLSpanElement | null;

    /** The CSS transform transition string for the deck card. */
    public get transition(): string {
        return transitionStyle("transform", tokens.collection);
    }

    // #endregion

    // #region Constructors

    /** Creates the focus-hop model for one stacked deck icon. */
    public constructor(source: DeckCardSource) {
        this.source = source;
        this.first = true;
        this.face = null;

        $effect(() => this.hopOnFocus());
    }

    // #endregion

    // #region Actions - Animation

    private hopOnFocus(): void {
        void this.source.focusedId;
        const focused = this.source.focused;
        untrack(() => {
            if (this.first) {
                this.first = false;
                return;
            }
            if (!focused || reducesMotion() || !this.face) return;
            const { duration, css } = timed(DeckCardModel.hopTiming);
            this.face.animate(
                [
                    { transform: "translateY(0px)", easing: css },
                    { transform: `translateY(${-this.source.size * DeckCardModel.hopShare}px)`, easing: css },
                    { transform: "translateY(0px)" },
                ],
                { duration },
            );
        });
    }

    // #endregion
}
