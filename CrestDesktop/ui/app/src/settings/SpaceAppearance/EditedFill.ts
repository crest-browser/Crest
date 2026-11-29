import { type ColorFill, type DrawnFill, SpaceGradientKind } from "@crest/contracts";

import type { FillKind, SpaceFill } from "../../spaces/space-fills";

/**
 * A fill the appearance editor's color well edits, as the Mac's
 * `CrestColorWell` binds one: one of a look's wells or one of its crest's
 * layers. It shows the fill as the core drew it and hands each fill its color
 * popover makes back to the editor, which the core applies.
 */
export abstract class EditedFill {
    // #region Variables

    /** The fill as the color popover's copy takes it, or null before the core has drawn it. */
    public get legacyFill(): SpaceFill | null {
        const picked = this.drawn?.picked;
        if (!picked) return null;
        return { colors: picked.colors, kind: picked.kind.name as FillKind, degrees: picked.degrees };
    }

    /** The look's texture as the color popover's copy takes it, or null where the popover shows none. */
    public get legacyTexture(): { readonly value: number; readonly onChange: (value: number) => void } | null {
        const value = this.texture;
        return value === null ? null : { value, onChange: (textureStrength) => this.changeTexture(textureStrength) };
    }

    // #endregion

    // #region Abstract Methods

    /** What the well and its popover are called. */
    public abstract get title(): string;

    /** The fill as the core drew it, or null before it has. */
    public abstract get drawn(): DrawnFill | null;

    /** Whether the fill shown is the person's latest, with nothing of theirs still on its way to the core. */
    public abstract get isSettled(): boolean;

    /** The look's texture where the well's popover shows it, or null where it does not. */
    public abstract get texture(): number | null;

    /** Hands the editor `fill`, one of the popover's steps. */
    public abstract commit(fill: ColorFill): void;

    /** Moves the look's texture, one of the popover's steps. */
    public abstract changeTexture(textureStrength: number): void;

    // #endregion

    // #region Actions - Popover

    /** Hands the editor the popover copy's `fill`. */
    public commitLegacy(fill: SpaceFill): void {
        this.commit({
            colors: fill.colors,
            kind: SpaceGradientKind.named(fill.kind) ?? SpaceGradientKind.linear,
            degrees: fill.degrees,
        });
    }

    // #endregion
}
