import type { CrestFinishChoice, SpaceBranding } from "@crest/contracts";

import type { SpaceAppearanceModel } from "../SpaceAppearance/SpaceAppearanceModel.svelte";
import { CrestChoice } from "./CrestChoice";

/** A crest finish the Finish step offers, which the core applies (`CrestFinishEdit`). */
export class CrestFinishTile extends CrestChoice {
    // #region Variables

    private readonly finish: CrestFinishChoice;

    // #endregion

    // #region Constructors

    public constructor(finish: CrestFinishChoice, selected: boolean, tile: SpaceBranding) {
        super(finish.name, finish.title, selected, tile);
        this.finish = finish;
    }

    // #endregion

    // #region Actions - Choosing

    public choose(editor: SpaceAppearanceModel): void {
        editor.chooseFinish(this.finish);
    }

    // #endregion
}
