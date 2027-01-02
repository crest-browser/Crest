import {
    type PaletteKey,
    type PaletteKeyActionVisitor,
    type ShortcutModifiers,
    visitPaletteKeyAction,
} from "@crest/contracts";

import type { PaletteInteraction } from "./PaletteInteraction.svelte";

/** Applies the core's ordered key actions to this editor and the rows already on screen. */
export class PaletteKeyActions implements PaletteKeyActionVisitor<boolean> {
    // #region Variables

    private readonly model: PaletteInteraction;
    private readonly mask: ShortcutModifiers;

    // #endregion

    // #region Constructors

    public constructor(model: PaletteInteraction, mask: ShortcutModifiers) {
        this.model = model;
        this.mask = mask;
    }

    // #endregion

    // #region Actions - Keys

    public take(key: PaletteKey): boolean {
        for (const action of key.actions) if (visitPaletteKeyAction(action, this)) return true;
        return false;
    }

    public nextRow(): boolean {
        this.model.step((row) => row.next);
        return true;
    }

    public previousRow(): boolean {
        this.model.step((row) => row.previous);
        return true;
    }

    public nextGroup(): boolean {
        this.model.step((row) => row.nextSection);
        return true;
    }

    public previousGroup(): boolean {
        this.model.step((row) => row.previousSection);
        return true;
    }

    public takeTabOffer(): boolean {
        const offer = this.model.tab;
        if (offer) this.model.perform(offer);
        return true;
    }

    public acceptCompletion(): boolean {
        return this.model.acceptCompletion();
    }

    public editAddress(): boolean {
        return this.model.fillSelectedAddress();
    }

    public leaveScope(): boolean {
        return this.model.leaveScope();
    }

    public rejectCompletion(): boolean {
        if (!this.model.completion) return false;
        this.model.rejectCompletion();
        return true;
    }

    public forgetResult(): boolean {
        return this.model.forget();
    }

    public runSelection(): boolean {
        const row = this.model.selected ?? this.model.rows[0];
        if (row) this.model.activate(row, this.mask);
        return true;
    }

    public runLocation(): boolean {
        const row = this.model.location;
        if (row) this.model.activate(row, this.mask);
        return true;
    }

    // #endregion
}
