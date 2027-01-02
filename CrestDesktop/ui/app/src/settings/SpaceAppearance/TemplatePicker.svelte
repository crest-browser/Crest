<script lang="ts">
    import { SetupLabel, SpaceHouseStyle } from "@crest/contracts";

    import { BannerLayers } from "../../shell/SpaceBanner";
    import { SpaceCrestIcon } from "../../spaces/SpaceIdentity";
    import { ChoiceTile } from "../CrestStudio";
    import type { LookEditor } from "./LookEditor.svelte";

    /**
     * BrowserSpaceTemplatePicker: the houses as templates, each its crest on a
     * short sidebar in its own colors. Choosing one gives the Space the crest
     * and the colors together.
     */
    let { editor }: { editor: LookEditor } = $props();
</script>

<div class="forge-starters" role="group" aria-label={SetupLabel.spaceTemplates.text} data-testid="space-templates">
    {#each SpaceHouseStyle.all as style (style.name)}
        <div class="forge-starter-group">
            <h4 class="forge-caps">{style.title}</h4>
            <div class="forge-gallery">
                {#each editor.tiles.houses.filter((tile) => tile.house.style === style) as tile (tile.house.name)}
                    <ChoiceTile
                        title={tile.house.title}
                        selected={editor.choices?.wornHouse === tile.house}
                        onChoose={() => editor.applyHouse(tile.house)}
                    >
                        <span class="forge-template-art">
                            <BannerLayers branding={tile.house.look} paint={tile.paint} width={64} height={58} />
                            <span class="forge-template-crest">
                                <SpaceCrestIcon branding={tile.house.look} paint={tile.paint} size={40} />
                            </span>
                        </span>
                    </ChoiceTile>
                {/each}
            </div>
        </div>
    {/each}
</div>
