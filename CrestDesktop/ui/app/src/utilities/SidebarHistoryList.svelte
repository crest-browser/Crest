<script lang="ts">
    import { untrack } from "svelte";

    import type { UtilityListSections } from "@crest/contracts";

    import { SidebarHistoryListModel } from "./SidebarHistoryListModel.svelte";
    import type { UtilityListModel } from "./UtilityListModel.svelte";
    import UtilitySectionHeading from "./UtilitySectionHeading.svelte";

    let { answer, list }: { answer: UtilityListSections; list: UtilityListModel } = $props();

    const history = new SidebarHistoryListModel(
        () => answer,
        () => list.answeredSearch,
    );
    const headingId = $props.id();
</script>

<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
<div
    class="utility-sections sidebar-history"
    {@attach (element) => history.observeViewport(element)}
    onscroll={(event) => history.scrolled(event.currentTarget)}
    onclick={(event) => list.dismissIfBlank(event)}
>
    <!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
    <div class="history-scroll-space" style:height={history.height} onclick={(event) => list.dismissIfBlank(event)}>
        {#each history.visibleSections as shown (shown.section.id)}
            <section class="history-section" style:top={shown.top}>
                <UtilitySectionHeading
                    section={shown.section}
                    id={headingId + shown.section.id}
                    observeSize={(heading) =>
                        history.observeHeading(
                            heading,
                            untrack(() => shown.section.id),
                        )}
                />
                <div role="list" aria-labelledby={headingId + shown.section.id}>
                    {#each shown.rows as entry (entry.row.id)}
                        {@const view = list.rows.of(entry.row)}
                        <div
                            class="history-row-slot"
                            style:top={entry.top}
                            style:height={history.rowHeight}
                            data-history-index={entry.index}
                            role="listitem"
                            aria-posinset={entry.sectionIndex + 1}
                            aria-setsize={shown.section.rows.length}
                        >
                            <view.component {...view.props} tabIndex={history.tabIndex(entry.index)} />
                        </div>
                    {/each}
                </div>
            </section>
        {/each}
    </div>
</div>

<style>
    .sidebar-history {
        overflow-anchor: none;
    }

    .history-scroll-space {
        position: relative;
    }

    .history-section,
    .history-row-slot {
        position: absolute;
        inset-inline: 0;
    }

    .history-row-slot > :global(.utility-row) {
        height: calc(100% - 4px);
    }
</style>
