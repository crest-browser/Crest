import type { CrestCharge, CrestChargeKind, CrestMonogramStyle } from "@crest/contracts";

// #region Types

interface EmblemSourceDefaults {
    readonly text: string | null;
    readonly style: CrestMonogramStyle | null;
}

// #endregion

/** One core emblem source and the fields it remembers while the person tries other sources. */
export class CrestEmblemSource {
    // #region Variables

    private readonly defaults: EmblemSourceDefaults;

    /** The core's identity for this source. */
    public readonly kind: CrestChargeKind;
    /** The text last picked in this source, if it takes text. */
    public text: string | null;
    /** The last monogram style, if the source takes one. */
    public style: CrestMonogramStyle | null;

    // #endregion

    // #region Constructors

    /** Keeps the source's original fields as fallbacks for an incomplete charge. */
    public constructor(kind: CrestChargeKind, defaults: EmblemSourceDefaults) {
        this.kind = kind;
        this.defaults = defaults;
        this.text = $state(defaults.text);
        this.style = $state.raw(defaults.style);
    }

    // #endregion

    // #region Actions - Charge

    /** Takes the fields the crest currently wears. */
    public restore(charge: CrestCharge): void {
        this.text = charge.text ?? this.defaults.text;
        if (this.defaults.style) this.style = charge.style ?? this.defaults.style;
    }

    /** Makes the charge for this source from its remembered fields. */
    public charge(): CrestCharge {
        return { kind: this.kind, symbol: null, text: this.text, style: this.style };
    }

    // #endregion
}
