import type { DrawnFill, SpaceBranding } from "@crest/contracts";

import { indigo } from "../branding";
import { accentFill, backgroundFill, crestLayerFill, drawnFill, type LookFills, slotFill } from "./space-fills";

/**
 * A look the Space editor holds as a draft, before it is saved, as a drawing
 * takes it: its wells, its palette's slots and its crest's entries, drawn as
 * the core's `SpaceBranding.Paint()` draws a saved look's. Each group is
 * worked out the first time a drawing asks for it. The editor keeps this
 * until it edits through the core; every saved Space's drawing reads the
 * paint the core resolves (`SpaceSettings.paint`).
 */
export class DraftFills implements LookFills {
    // #region Variables

    private readonly branding: SpaceBranding;
    private drawnWells: readonly DrawnFill[] | null = null;
    private drawnSlots: readonly DrawnFill[] | null = null;
    private drawnCrestEntries: readonly DrawnFill[] | null = null;

    /** The Background, Accent and Pattern, by `SpaceWell.slot`. */
    public get wells(): readonly DrawnFill[] {
        this.drawnWells ??= [backgroundFill(this.branding), accentFill(this.branding), slotFill(this.branding, 2)].map(
            (fill) => drawnFill(fill),
        );
        return this.drawnWells;
    }

    /** The palette's colors, each with the gradient it runs into. */
    public get slots(): readonly DrawnFill[] {
        const colors = this.branding.colors.colors;
        this.drawnSlots ??= (colors.length > 0 ? colors : [indigo]).map((_, slot) =>
            drawnFill(slotFill(this.branding, slot)),
        );
        return this.drawnSlots;
    }

    /** The colors the crest's layer indices point into: its own palette's, or the Space's. */
    public get crestEntries(): readonly DrawnFill[] {
        const count = Math.max(1, this.branding.crest.palette?.colors.length || this.branding.colors.colors.length);
        this.drawnCrestEntries ??= Array.from({ length: count }, (_, entry) =>
            drawnFill(crestLayerFill(this.branding, entry)),
        );
        return this.drawnCrestEntries;
    }

    // #endregion

    // #region Constructors

    public constructor(branding: SpaceBranding) {
        this.branding = branding;
    }

    // #endregion
}
