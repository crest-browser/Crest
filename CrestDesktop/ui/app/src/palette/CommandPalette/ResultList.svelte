<script lang="ts">
    import { untrack } from "svelte";

    import { PaletteLabel } from "@crest/contracts";

    import type { PaletteListView, PaletteProps } from "./PaletteListView";
    import type { PaletteResultArea } from "./PaletteResultArea";
    import { PaletteResultListModel } from "./PaletteResultListModel.svelte";
    import Row from "./Row.svelte";

    /** Shows the core's groups and lets the keyboard scroll the current selection. */
    let props: PaletteProps & {
        size: PaletteResultArea;
        list: PaletteListView;
    } = $props();

    const results = new PaletteResultListModel(untrack(() => props));
</script>

{#snippet rows(items: typeof props.model.rows)}
    {#each items as row (row.id)}
        <Row model={props.model} {row} bindings={props.bindings} tabs={props.tabs} list={props.list} />
    {/each}
{/snippet}

<div class="spoken-status" role="status" aria-live="polite">{props.list.announcement}</div>

<div
    class="palette-results"
    bind:this={results.element}
    id={props.list.id}
    role="listbox"
    aria-label={PaletteLabel.resultsTitle.text}
    style:height={props.size.height}
    style:max-height={props.size.maxHeight}
>
    {#each props.model.groups as group (group.section.tag)}
        {#if group.rows.length > 0}
            {#if group.section.title}
                <div class="palette-group" role="group" aria-label={group.section.title}>
                    <div class="palette-group-title" aria-hidden="true">{group.section.title}</div>
                    {@render rows(group.rows)}
                </div>
            {:else}
                {@render rows(group.rows)}
            {/if}
        {/if}
    {/each}
</div>
