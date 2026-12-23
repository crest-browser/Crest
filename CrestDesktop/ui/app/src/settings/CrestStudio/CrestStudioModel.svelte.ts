import {
    type CrestCharge,
    CrestChargeKind,
    type CrestChargeLayout,
    CrestFinishChoice,
    CrestStudioStep,
    type CrestSymbol,
    type LookChoicesAnswer,
    type PaintedLook,
    type SpaceBranding,
    type SpaceCrest,
    SpaceIconStyle,
    type SpacePaint,
} from "@crest/contracts";

import type { Choice } from "../controls";
import type { SpaceAppearanceModel } from "../SpaceAppearance/SpaceAppearanceModel.svelte";
import type { CrestChoice } from "./CrestChoice";
import { CrestFinishTile } from "./CrestFinishTile";
import { CrestPartChoice } from "./CrestPartChoice";
import { CrestStudioPage } from "./CrestStudioPage";

// #region Types

/** A part of a crest a Crest Studio step offers, as the core's crest parts describe themselves. */
interface CrestPart {
    readonly name: string;
    readonly title: string;
}

// #endregion

/**
 * The Crest section under More Customization, as the Mac's BrowserCrestForge
 * steps through a crest: the core's steps (`CrestStudioStep.all`), the one
 * shown, which the page keeps as it moves between Spaces, as the Mac's
 * `forgeStep` does, and its gallery of the crest wearing each part the core
 * offers, in its order (`LookChoices`), each finish, or the emblem's controls.
 * Its tiles draw from the editor's preview, which holds still while a drag
 * runs.
 */
export class CrestStudioModel {
    // #region Static Variables

    /** BrowserCrestForgeMetrics.tileCrestSize. */
    public static readonly tileCrest = 56;

    /** The step every Appearance page opens on: the one last shown, which outlives a page. */
    private static remembered: CrestStudioStep = CrestStudioStep.shape;

    // #endregion

    // #region Variables

    /** The steps, for the step bar. */
    public readonly steps: readonly Choice<CrestStudioStep>[] = CrestStudioStep.all.map((step) => ({
        value: step,
        label: step.title,
    }));

    private readonly editor: SpaceAppearanceModel;
    private shown = $state.raw<CrestStudioStep>(CrestStudioModel.remembered);

    /** The step shown. */
    public get step(): CrestStudioStep {
        return this.shown;
    }

    /** The tiles the step shows, or null where it shows the emblem's controls. */
    public get choices(): readonly CrestChoice[] | null {
        return CrestStudioPage.of(this.shown).choices(this);
    }

    /** What the tiles' crests are drawn in: the preview's paint, since no tile changes a crest's colors. */
    public get tilePaint(): SpacePaint {
        return this.editor.preview.paint;
    }

    /** The figure the Space's crest bears, as the core says (`SpacePaint.charge`). */
    public get charge(): CrestCharge {
        return this.editor.paint.charge;
    }

    /** The figure the emblem's Source resets to. */
    public get defaultCharge(): CrestCharge {
        return this.editor.defaultCharge;
    }

    /** The arrangements the emblem offers, in the core's order, or none before the core has answered. */
    public get arrangements(): readonly CrestChargeLayout[] {
        return this.editor.choices?.arrangements ?? [];
    }

    // #endregion

    // #region Constructors

    public constructor(editor: SpaceAppearanceModel) {
        this.editor = editor;
    }

    // #endregion

    // #region Actions - Steps

    /** Shows `step`, which later pages open on. */
    public open(step: CrestStudioStep): void {
        CrestStudioModel.remembered = step;
        this.shown = step;
    }

    /** Makes the Space's look wear `choice`. */
    public choose(choice: CrestChoice): void {
        choice.choose(this.editor);
    }

    // #endregion

    // #region Actions - Galleries

    /**
     * The parts the core's `offered` says the step shows, in its order, each as
     * a tile of the crest `read` and `write` reach it on; none before the core
     * has answered.
     */
    public parts<T extends CrestPart>(
        offered: (choices: LookChoicesAnswer) => readonly T[],
        read: (crest: SpaceCrest) => T,
        write: (crest: SpaceCrest, part: T) => SpaceCrest,
    ): readonly CrestChoice[] {
        const choices = this.editor.choices;
        if (!choices) return [];
        const worn = read(this.editor.look.crest);
        const preview = this.editor.preview.look;
        return offered(choices).map(
            (part) =>
                new CrestPartChoice(
                    part.name,
                    part.title,
                    part === worn,
                    this.tile(preview, write(preview.crest, part)),
                    write(this.editor.look.crest, part),
                ),
        );
    }

    /** Each finish, the one the core says the crest wears selected. */
    public finishes(): readonly CrestChoice[] {
        const preview = this.editor.preview.look;
        const worn = this.editor.choices?.wornFinish ?? null;
        return CrestFinishChoice.all.map(
            (finish) =>
                new CrestFinishTile(
                    finish,
                    finish === worn,
                    this.tile(preview, { ...preview.crest, finish: finish.finish, depth: finish.depth }),
                ),
        );
    }

    /** The emblem gallery's tile for the heraldic `symbol`: the preview's crest bearing it, in the preview's paint. */
    public emblemTile(symbol: CrestSymbol): PaintedLook {
        const preview = this.editor.preview;
        const figure: CrestCharge = { kind: CrestChargeKind.heraldic, symbol, text: null, style: null };
        return {
            look: this.tile(preview.look, { ...preview.look.crest, symbol, charge: figure }),
            paint: { ...preview.paint, charge: figure },
        };
    }

    /** `look` drawn as a crest wearing `crest`, as a tile shows it. */
    private tile(look: SpaceBranding, crest: SpaceCrest): SpaceBranding {
        return { ...look, iconStyle: SpaceIconStyle.layeredCrest, crest };
    }

    // #endregion
}
