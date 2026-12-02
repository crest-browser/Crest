import { type CrestCharge, CrestChargeKind } from "@crest/contracts";

import type { SpaceAppearanceModel } from "../SpaceAppearance/SpaceAppearanceModel.svelte";
import { CrestEmblemSource } from "./CrestEmblemSource.svelte";

/** The heraldry source, which bears the symbol the crest itself currently wears. */
export class CrestHeraldicEmblemSource extends CrestEmblemSource {
    // #region Variables

    private readonly editor: SpaceAppearanceModel;

    // #endregion

    // #region Constructors

    /** Reads the heraldic symbol from this editor's look. */
    public constructor(editor: SpaceAppearanceModel) {
        super(CrestChargeKind.heraldic, { text: null, style: null });
        this.editor = editor;
    }

    // #endregion

    // #region Actions - Charge

    /** Makes a heraldic charge wearing the crest's symbol. */
    public override charge(): CrestCharge {
        return { kind: this.kind, symbol: this.editor.look.crest.symbol, text: null, style: null };
    }

    // #endregion
}
