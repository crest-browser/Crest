<script lang="ts">
    import { untrack } from "svelte";

    import { LibraryLayout, type UtilityListSections } from "@crest/contracts";

    import type { UtilityListModel } from "../UtilityListModel.svelte";
    import LibraryRunningHead from "./LibraryRunningHead.svelte";
    import { LibraryTimelineModel } from "./LibraryTimelineModel.svelte";
    import "./library.css";

    let { answer, list }: { answer: UtilityListSections; list: UtilityListModel } = $props();
    const grid = $derived(list.layout === LibraryLayout.grid);
    const headingId = $props.id();
    const timeline = new LibraryTimelineModel({
        get answer() {
            return answer;
        },
        get search() {
            return list.answeredSearch;
        },
        get grid() {
            return grid;
        },
    });
</script>

<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
<div
    class={["library-scroll timeline", grid ? "library-tiles" : "library-rows"]}
    {@attach (element) => timeline.observeViewport(element)}
    onscroll={(event) => timeline.scrolled(event.currentTarget)}
    onclick={(event) => list.dismissIfBlank(event)}
>
    <!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
    <div class="timeline-space" style:height="{timeline.height}px" onclick={(event) => list.dismissIfBlank(event)}>
        {#if grid}
            <div
                class="library-tile-grid timeline-track-probe"
                aria-hidden="true"
                inert
                {@attach (element) => timeline.observeTracks(element)}
            ></div>
        {/if}
        {#each timeline.visibleSections as group (group.section.section.id)}
            {@const section = group.section.section}
            <!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
            <section
                class="library-section timeline-section"
                style:top="{group.section.top}px"
                onclick={(event) => list.dismissIfBlank(event)}
            >
                <div
                    class="timeline-heading"
                    {@attach (element) =>
                        timeline.observeHeading(
                            element,
                            untrack(() => section.id),
                        )}
                >
                    <LibraryRunningHead
                        id={headingId + section.id}
                        title={section.title}
                        caption={section.caption}
                        tiles={grid}
                    />
                </div>
                <div role="list" aria-labelledby={headingId + section.id}>
                    {#each group.items as item (item.row.id)}
                        {@const view = grid ? list.tiles.of(item.row) : list.rows.of(item.row)}
                        <div
                            class="timeline-item"
                            style:top="{item.line.top - group.section.top}px"
                            style:inset-inline-start="{item.track.offset}px"
                            style:inline-size={item.track.width === null ? "100%" : `${item.track.width}px`}
                            data-timeline-index={item.index}
                            role="listitem"
                            tabindex="-1"
                            aria-posinset={item.sectionIndex + 1}
                            aria-setsize={section.rows.length}
                            {@attach (element) =>
                                timeline.observeItem(
                                    element,
                                    untrack(() => item.row.id),
                                )}
                        >
                            <view.component {...view.props} hand={timeline.hand(item.row.id)} />
                        </div>
                    {/each}
                </div>
            </section>
        {/each}
    </div>
</div>

<style>
    .timeline {
        overflow-anchor: none;
    }

    .timeline-space {
        position: relative;
    }

    .timeline-section,
    .timeline-track-probe {
        position: absolute;
        inset-inline: 0;
    }

    .timeline-track-probe {
        top: 0;
        visibility: hidden;
        pointer-events: none;
    }

    .timeline-item {
        position: absolute;
    }

    .timeline-heading,
    .timeline-item {
        display: flow-root;
    }

    .timeline-heading :global(.library-running-head) {
        flex-wrap: wrap;
        row-gap: 0;
        white-space: normal;
    }

    .timeline-heading :global(:is(.library-running-title, .library-running-caption)) {
        max-inline-size: 100%;
        overflow-wrap: anywhere;
    }
</style>
