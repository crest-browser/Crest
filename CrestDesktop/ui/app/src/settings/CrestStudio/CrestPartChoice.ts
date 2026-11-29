import type { SpaceBranding, SpaceCrest } from "@crest/contracts";

import type { SpaceAppearanceModel } from "../SpaceAppearance/SpaceAppearanceModel.svelte";
import { CrestChoice } from "./CrestChoice";

/** A part of a crest a Crest Studio gallery offers, a shape, field, band or border, which the look's crest takes. */
export class CrestPartChoice extends CrestChoice {
    // #region Variables

    /** The Space's crest wearing the part. */
    private readonly crest: SpaceCrest;

    // #endregion

    // #region Constructors

    public constructor(name: string, title: string, selected: boolean, tile: SpaceBranding, crest: SpaceCrest) {
        super(name, title, selected, tile);
        this.crest = crest;
    }

    // #endregion

    // #region Actions - Choosing

    public choose(editor: SpaceAppearanceModel): void {
        editor.writeCrest(this.crest);
    }

    // #endregion
}
