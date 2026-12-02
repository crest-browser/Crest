<script lang="ts">
    import { type SiteControlActionReading, SiteControlLabel, type SiteControlTarget } from "@crest/contracts";
    import { glyphs } from "@crest/design";

    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { SiteControlPanelModel } from "./SiteControlPanelModel.svelte";

    let { model, target }: { model: SiteControlPanelModel; target: SiteControlTarget } = $props();
    const strip = $derived(model.strip);
</script>

{#snippet face(item: SiteControlActionReading)}
    <SymbolIcon name={item.symbol} role={glyphs.row} />
    <span class="title">{item.shortTitle}</span>
{/snippet}

<div class="action-strip" data-site-strip>
    {#each strip.slots as item, index (item?.action ?? index)}
        {@const name =
            item && !model.editing ? item.title : SiteControlLabel.selectSlot.text.replace("%@", String(index + 1))}
        <button
            type="button"
            class={["site-control-action", "tile", strip.carries(item) && "carried"]}
            aria-label={model.editing && item ? `${name}, ${item.title}` : name}
            aria-pressed={model.editing
                ? strip.selectedSlot === index
                : item?.action.onWhileTabIs
                  ? item.isOn
                  : undefined}
            aria-disabled={model.editing ? index > (model.content?.actions.length ?? 0) : !item?.isAvailable}
            title={item ? strip.help(item) : name}
            data-site-slot
            onpointerdown={(event) => item && strip.begin(event, item, index)}
            onkeydown={(event) => strip.keyDown(event, item, index)}
            oncontextmenu={(event) => item && model.openSlotMenu(event, index, item, target)}
            onclick={(event) => model.activateSlot(event, index, item, target)}
        >
            {#if model.editing}<span class="rank" aria-hidden="true">{index + 1}</span>{/if}
            {#if item}
                {@render face(item)}
            {:else}
                <SymbolIcon name="plus" role={glyphs.row} />
            {/if}
        </button>
    {/each}
</div>

{#if strip.preview}
    <div
        class="site-control-action tile lift"
        aria-hidden="true"
        style:width={strip.previewWidth}
        style:transform={strip.previewTransform}
    >
        {@render face(strip.preview)}
    </div>
{/if}

<style>
    .action-strip {
        display: flex;
        gap: var(--crest-space-small);
    }

    .tile {
        position: relative;
        flex-direction: column;
        height: var(--crest-layout-site-controls-action-height);
        gap: var(--crest-space-extraExtraSmall);
        padding-inline: var(--crest-space-extraExtraSmall);
        font: var(--crest-type-metadata);
        touch-action: none;
    }

    .tile[aria-pressed="true"] {
        box-shadow: inset 0 0 0 var(--crest-layout-hairline) currentColor;
        color: var(--site-accent);
    }

    .tile[aria-disabled="true"] {
        opacity: var(--crest-opacity-disabled);
    }

    .tile.carried {
        opacity: 0;
    }

    .title {
        overflow: hidden;
        max-width: 100%;
        white-space: nowrap;
        text-overflow: ellipsis;
    }

    .rank {
        position: absolute;
        inset-inline-start: var(--crest-space-extraSmall);
        inset-block-start: var(--crest-space-extraExtraSmall);
    }

    @media (forced-colors: active) {
        .tile[aria-pressed="true"] {
            outline: var(--crest-layout-hairline) solid Highlight;
            outline-offset: calc(-1 * var(--crest-layout-hairline));
        }
    }

    .lift {
        position: absolute;
        inset: 0 auto auto 0;
        z-index: 2;
        pointer-events: none;
        box-shadow: var(--crest-elevation-panel);
        background: var(--prompt-surface);
    }
</style>
