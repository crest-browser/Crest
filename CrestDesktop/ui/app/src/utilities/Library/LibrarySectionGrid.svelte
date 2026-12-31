<script lang="ts">
    import type { UtilityListSections } from "@crest/contracts";

    import type { UtilityListModel } from "../UtilityListModel.svelte";
    import LibraryRunningHead from "./LibraryRunningHead.svelte";
    import "./library.css";

    /**
     * The Library's tiles, as the Mac's BrowserUtilityListSectionGrid: each
     * day under its running head, as the rows are, its pages and files two or
     * more to a row as the sidebar's width allows. A click between the tiles
     * puts the Library away.
     */
    let { answer, list }: { answer: UtilityListSections; list: UtilityListModel } = $props();
</script>

<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
<div class="library-scroll library-tiles" onclick={(event) => list.dismissIfBlank(event)}>
    {#each answer.sections as section (section.id)}
        <LibraryRunningHead title={section.title} caption={section.caption} tiles />
        <!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
        <div class="library-tile-grid" onclick={(event) => list.dismissIfBlank(event)}>
            {#each section.rows as row (row.id)}
                {@const view = list.tiles.of(row)}
                <view.component {...view.props} />
            {/each}
        </div>
    {/each}
    {#if answer.next}
        <div aria-hidden="true" {@attach (end) => list.watchEnd(end, answer)}></div>
    {/if}
</div>
