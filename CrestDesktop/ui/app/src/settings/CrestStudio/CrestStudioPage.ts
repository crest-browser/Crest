import { CrestStudioStep } from "@crest/contracts";

import type { CrestChoice } from "./CrestChoice";
import type { CrestStudioModel } from "./CrestStudioModel.svelte";

/**
 * What each of the core's Crest Studio steps shows, as the Mac's
 * BrowserCrestForge lays them out: a gallery of the crest wearing each part
 * the core says the step offers (`LookChoices`), Shape, Field, Band and
 * Border; the finishes; or, for
 * Emblem, its source and arrangement instead of a gallery. The one place a
 * step is paired with what the interface draws for it.
 */
export class CrestStudioPage {
    // #region Static Variables

    public static readonly shape = new CrestStudioPage(CrestStudioStep.shape, (studio) =>
        studio.parts(
            (choices) => choices.shapes,
            (crest) => crest.backplate,
            (crest, backplate) => ({ ...crest, backplate }),
        ),
    );

    public static readonly field = new CrestStudioPage(CrestStudioStep.field, (studio) =>
        studio.parts(
            (choices) => choices.fields,
            (crest) => crest.fieldDivision,
            (crest, fieldDivision) => ({ ...crest, fieldDivision }),
        ),
    );

    public static readonly band = new CrestStudioPage(CrestStudioStep.band, (studio) =>
        studio.parts(
            (choices) => choices.bands,
            (crest) => crest.ordinary,
            (crest, ordinary) => ({ ...crest, ordinary }),
        ),
    );

    public static readonly emblem = new CrestStudioPage(CrestStudioStep.emblem, () => null);

    public static readonly border = new CrestStudioPage(CrestStudioStep.border, (studio) =>
        studio.parts(
            (choices) => choices.borders,
            (crest) => crest.trim,
            (crest, trim) => ({ ...crest, trim }),
        ),
    );

    public static readonly finish = new CrestStudioPage(CrestStudioStep.finish, (studio) => studio.finishes());

    public static readonly all: readonly CrestStudioPage[] = [
        CrestStudioPage.shape,
        CrestStudioPage.field,
        CrestStudioPage.band,
        CrestStudioPage.emblem,
        CrestStudioPage.border,
        CrestStudioPage.finish,
    ];

    // #endregion

    // #region Variables

    /** The core's step this page shows. */
    public readonly step: CrestStudioStep;
    private readonly gallery: (studio: CrestStudioModel) => readonly CrestChoice[] | null;

    // #endregion

    // #region Constructors

    private constructor(step: CrestStudioStep, gallery: (studio: CrestStudioModel) => readonly CrestChoice[] | null) {
        this.step = step;
        this.gallery = gallery;
    }

    // #endregion

    // #region Actions - Lookup

    /** The page that shows `step`. */
    public static of(step: CrestStudioStep): CrestStudioPage {
        return CrestStudioPage.all.find((page) => page.step === step) ?? CrestStudioPage.shape;
    }

    // #endregion

    // #region Actions - Gallery

    /** The tiles `studio`'s step shows, or null where the step shows the emblem's controls instead. */
    public choices(studio: CrestStudioModel): readonly CrestChoice[] | null {
        return this.gallery(studio);
    }

    // #endregion
}
