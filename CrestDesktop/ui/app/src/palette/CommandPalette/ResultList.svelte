<script lang="ts">
    import { untrack } from "svelte";

    import { PaletteLabel } from "@crest/contracts";

    import type { PaletteListView, PaletteProps } from "./PaletteListView";
    import Row from "./Row.svelte";

    /** Shows the core's groups and lets the keyboard scroll the current selection. */
    let {
        model,
        bindings,
        tabs,
        size,
        list,
    }: PaletteProps & {
        size: { readonly height: number } | { readonly maxHeight: number };
        list: PaletteListView;
    } = $props();

    let element = $state<HTMLDivElement>();
    $effect(() => {
        void model.keyboardRevision;
        const native = element;
        untrack(() => list.scroll(native));
    });
</script>

{#snippet rows(items: typeof model.rows)}
    {#each items as row (row.id)}
        <Row {model} {row} {bindings} {tabs} {list} />
    {/each}
{/snippet}

<div
    class="palette-results"
    bind:this={element}
    id={list.id}
    role="listbox"
    aria-label={PaletteLabel.resultsTitle.text}
    style:height={"height" in size ? `${size.height}px` : undefined}
    style:max-height={"maxHeight" in size ? `${size.maxHeight}px` : undefined}
>
    {#each model.groups as group (group.section.tag)}
        {#if group.rows.length > 0}
            {#if group.section.title}
                <div class="palette-group">
                    <div class="palette-group-title">{group.section.title}</div>
                    {@render rows(group.rows)}
                </div>
            {:else}
                {@render rows(group.rows)}
            {/if}
        {/if}
    {/each}
</div>
