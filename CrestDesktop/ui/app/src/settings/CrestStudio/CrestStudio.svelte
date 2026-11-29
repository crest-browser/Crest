<script lang="ts">
    import { SpaceCrestIcon } from "../../spaces/SpaceIdentity";
    import { Segmented } from "../controls";
    import type { SpaceAppearanceModel } from "../SpaceAppearance/SpaceAppearanceModel.svelte";
    import ChoiceTile from "./ChoiceTile.svelte";
    import CrestEmblem from "./CrestEmblem.svelte";
    import { CrestStudioModel } from "./CrestStudioModel.svelte";

    /**
     * The Crest section under More Customization, for a crest icon: the
     * Mac's step bar, Shape, Field, Band, Emblem, Border and Finish, over the
     * step's gallery of crests wearing each choice, or for Emblem its source
     * and arrangement (`CrestStudioModel`).
     */
    let { editor }: { editor: SpaceAppearanceModel } = $props();

    const studio = $derived(editor.studio);
    const choices = $derived(studio.choices);
</script>

<section class="settings-group" aria-label="Crest">
    <div class="settings-group-header forge-step-header">
        <h3>Crest</h3>
        <div data-testid="space-forge-steps">
            <Segmented
                label="Crest Studio step"
                value={studio.step}
                choices={studio.steps}
                onChange={(step) => studio.open(step)}
            />
        </div>
    </div>
    <div class="settings-card">
        {#if choices}
            <div class="forge-gallery" data-testid="space-forge-gallery">
                {#each choices as choice (choice.name)}
                    <ChoiceTile title={choice.title} selected={choice.selected} onChoose={() => studio.choose(choice)}>
                        <SpaceCrestIcon
                            branding={choice.tile}
                            paint={studio.tilePaint}
                            size={CrestStudioModel.tileCrest}
                        />
                    </ChoiceTile>
                {/each}
            </div>
        {:else}
            <CrestEmblem
                branding={editor.look}
                preview={editor.preview.look}
                paint={studio.tilePaint}
                defaults={editor.defaults}
                write={(look) => editor.write(look)}
            />
        {/if}
    </div>
</section>
