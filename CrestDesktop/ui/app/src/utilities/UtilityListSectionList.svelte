<script lang="ts">
    import type { UtilityListSections } from "@crest/contracts";

    import LibraryRunningHead from "./Library/LibraryRunningHead.svelte";
    import type { UtilityListModel } from "./UtilityListModel.svelte";

    /**
     * The Library's rows, each day under its running head, newest first, as
     * the Mac's BrowserUtilityListSectionList. A click on the space between
     * the rows puts the Library away.
     */
    let { answer, list }: { answer: UtilityListSections; list: UtilityListModel } = $props();
</script>

<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
<div class="library-scroll library-rows" onclick={(event) => list.dismissIfBlank(event)}>
    {#each answer.sections as section (section.id)}
        <!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
        <section class="library-section" onclick={(event) => list.dismissIfBlank(event)}>
            <LibraryRunningHead title={section.title} caption={section.caption} />
            {#each section.rows as row (row.id)}
                {@const view = list.rows.of(row)}
                <view.component {...view.props} />
            {/each}
        </section>
    {/each}
    {#if answer.next}
        <div aria-hidden="true" {@attach (end) => list.watchEnd(end, answer)}></div>
    {/if}
</div>
