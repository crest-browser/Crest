import type { Component } from "svelte";

import type { Intent } from "@crest/contracts";

import type { Session } from "../Session";
import { RadioNavigation } from "./controls/RadioNavigation";

// #region Types

/** One card of an Appearance choice: its title, what it says of itself, whether it is chosen, and the intent it sends. */
export interface AppearanceCard {
    readonly title: string;
    /** What the choice does, in a few words, where the title leaves it open. */
    readonly note: string | null;
    readonly isChosen: boolean;
    readonly choosing: Intent;
}

// #endregion

/** The picture, selection and keyboard navigation use one snapshot of the cards per change. */
export abstract class AppearanceCards<Card extends AppearanceCard = AppearanceCard> {
    // #region Variables

    protected readonly session: Session;
    public readonly choices = $derived.by(() => this.cards.map((value) => ({ value })));
    private readonly chosen = $derived(
        Math.max(
            0,
            this.choices.findIndex(({ value }) => value.isChosen),
        ),
    );

    // #endregion

    // #region Constructors

    protected constructor(session: Session) {
        this.session = session;
    }

    // #endregion

    // #region Abstract Methods

    /** The picture a card draws. */
    public abstract readonly picture: Component<{ card: Card }>;

    /** The cards, in the order of the choice's options. */
    public abstract get cards(): readonly Card[];

    // #endregion

    // #region Actions - Choosing

    /** Chooses `card`'s option. */
    public choose(card: Card): void {
        void this.session.core.send(card.choosing).catch(() => undefined);
    }

    /** Whether the card at `index` takes Tab, which the chosen card does, or the first while none is. */
    public takesTab(index: number): boolean {
        return index === this.chosen;
    }

    /** The arrow keys on the card at `index`, which choose and focus the next or previous card, as a radio group's do. */
    public keys(index: number): (event: KeyboardEvent & { currentTarget: HTMLElement }) => void {
        return RadioNavigation.handler(this.choices, index, (card) => this.choose(card));
    }

    // #endregion
}
