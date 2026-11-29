import {
    CrestFinishChoice,
    CrestStudioStep,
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
    readonly isOffered: boolean;
}

// #endregion

/**
 * The Crest section under More Customization, as the Mac's BrowserCrestForge
 * steps through a crest: the core's steps (`CrestStudioStep.all`), the one
 * shown, which the page keeps as it moves between Spaces, as the Mac's
 * `forgeStep` does, and its gallery of the crest wearing each part the core
 * offers (`isOffered`), each finish, or the emblem's controls. Its tiles draw
 * from the editor's preview, which holds still while a drag runs.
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
     * The parts of `all` the core offers, and the one the crest wears where it
     * is not offered, each as a tile of the crest `read` and `write` reach it on.
     */
    public parts<T extends CrestPart>(
        all: readonly T[],
        read: (crest: SpaceCrest) => T,
        write: (crest: SpaceCrest, part: T) => SpaceCrest,
    ): readonly CrestChoice[] {
        const offered = all.filter((part) => part.isOffered);
        const worn = read(this.editor.look.crest);
        const parts = offered.includes(worn) ? offered : [...offered, worn];
        const preview = this.editor.preview.look;
        return parts.map(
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

    /** `look` drawn as a crest wearing `crest`, as a tile shows it. */
    private tile(look: SpaceBranding, crest: SpaceCrest): SpaceBranding {
        return { ...look, iconStyle: SpaceIconStyle.layeredCrest, crest };
    }

    // #endregion
}
