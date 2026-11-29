<script lang="ts">
    import { untrack } from "svelte";

    import { SpectrumHue } from "@crest/contracts";
    import { entranceScale, motion as tokens } from "@crest/design";

    import type { CoreConnection } from "../boot";
    import { css } from "../branding";
    import { presence, reducesMotion } from "../motion";
    import SymbolIcon from "../SymbolIcon.svelte";
    import AngleKnob from "./AngleKnob.svelte";
    import { ColorFillDraft } from "./ColorFillDraft.svelte";
    import ColorSlider from "./ColorSlider.svelte";
    import ColorWheel from "./ColorWheel.svelte";
    import type { EditedFill } from "./SpaceAppearance/EditedFill";

    /**
     * CrestColorPopover's content: the color wheel with a handle for each of
     * the fill's colors; minus and plus under it, with the gradient's direction
     * and the link at either end once there are two colors; the chosen color's
     * Brightness; the Texture where the well has one; and the core's spectrum
     * (`SpectrumHue`). It edits its own copy of the well's fill
     * (`ColorFillDraft`), in which every gradient runs straight, and which reaches
     * the well at most every 33 ms; `flush` hands over what is pending at once,
     * as the popover closes.
     */
    let {
        session,
        well,
        flush,
    }: {
        session: CoreConnection;
        well: EditedFill;
        flush: { current: (() => void) | null };
    } = $props();

    const draft = new ColorFillDraft(
        untrack(() => session),
        untrack(() => well),
        untrack(() => flush),
    );
    const reduced = $derived(reducesMotion());
    const selectionMotion = $derived(reduced ? { duration: 0 } : tokens.selection);
    const firstColor = $derived(draft.fill.colors[0]);
</script>

<div class="color-popover-content">
    <div class="color-popover-wheel-group">
        <ColorWheel
            fill={draft.fill}
            ids={draft.ids}
            selection={draft.chosenIndex}
            springs={draft.springs}
            reducesMotion={reduced}
            onChoose={(index) => draft.choose(index)}
            onPlace={(color, index, springs) => draft.move(color, index, springs)}
        />
        <div class="color-popover-controls">
            <div class="color-popover-count">
                <button
                    type="button"
                    class="color-popover-button"
                    aria-label="Remove Color"
                    title="Remove Color"
                    disabled={!draft.canRemove}
                    onclick={() => draft.remove()}
                >
                    <SymbolIcon name="minus" size={17} strokeWidth={2.25} />
                </button>
                <button
                    type="button"
                    class="color-popover-button"
                    aria-label="Add Color"
                    title="Add Color"
                    disabled={!draft.canAdd}
                    onclick={() => draft.add()}
                >
                    <SymbolIcon name="plus" size={17} strokeWidth={2.25} />
                </button>
            </div>
            {#if draft.showsDirection}
                <div
                    class="color-popover-leading"
                    in:presence={{ pose: { opacity: 0, scale: entranceScale }, timing: selectionMotion }}
                    out:presence={{ pose: { opacity: 0, scale: entranceScale }, timing: selectionMotion }}
                >
                    <AngleKnob degrees={draft.fill.degrees} onChange={(degrees) => draft.turn(degrees)} />
                </div>
            {/if}
            {#if draft.isGradient}
                <div
                    class="color-popover-trailing"
                    in:presence={{ pose: { opacity: 0, scale: entranceScale }, timing: selectionMotion }}
                    out:presence={{ pose: { opacity: 0, scale: entranceScale }, timing: selectionMotion }}
                >
                    <button
                        type="button"
                        class={["color-link", draft.isLinked && "on"]}
                        data-testid="color-link"
                        aria-label={draft.isLinked ? "Unlink Colors" : "Link Colors"}
                        aria-pressed={draft.isLinked}
                        title={draft.isLinked ? "Unlink Colors" : "Link Colors"}
                        onclick={() => draft.toggleLink()}
                    >
                        <SymbolIcon name="link" size={16} strokeWidth={2.25} />
                    </button>
                </div>
            {/if}
        </div>
    </div>
    <ColorSlider
        title="Brightness"
        value={draft.chosen.lightness}
        track={draft.brightnessTrack}
        thumb={draft.chosenColor}
        onChange={(lightness) => draft.brighten(lightness)}
    />
    {#if well.texture !== null}
        <ColorSlider
            title="Texture"
            value={well.texture ?? 0}
            track={[firstColor, firstColor]}
            thumb={firstColor}
            showsGrain
            onChange={(textureStrength) => well.changeTexture(textureStrength)}
        />
    {/if}
    <div class="color-spectrum" role="group" aria-label="Spectrum">
        {#each SpectrumHue.all as hue (hue.name)}
            {@const selected = draft.isPicked(hue)}
            <span class="color-spectrum-slot">
                <button
                    type="button"
                    class={["color-spectrum-swatch", selected && "selected"]}
                    aria-label={hue.title}
                    aria-pressed={selected}
                    title={hue.title}
                    onclick={() => draft.pick(hue)}
                >
                    <span class="color-spectrum-dot" style:background={css(hue.color)}></span>
                </button>
            </span>
        {/each}
    </div>
</div>
