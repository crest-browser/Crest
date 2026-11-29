<script lang="ts">
    import { untrack } from "svelte";

    import type { HistoryEntryState, SpaceState, UtilityFilter, UtilitySurface } from "@crest/contracts";

    import type { Session } from "../boot";
    import type { Downloads } from "../Downloads.svelte";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { UtilityListController } from "./UtilityListController.svelte";
    import { UtilityRowView } from "./UtilityRowView";

    /**
     * A Space's utility list in its sidebar page, in place of its tabs, as the
     * Mac's SpaceSidebarUtilityContent: the search toolbar standing where the
     * address field stood, with its filter menu, and below it the list grouped
     * by when, or what to say when there is nothing to list. A click on the
     * list's blank space puts it away.
     */
    let {
        session,
        surface,
        space,
        downloads,
        searchText,
        onSearchText,
        filter,
        onFilter,
        onOpenHistory,
        onRestored,
        onClearHistory,
        onDismiss,
    }: {
        session: Session;
        surface: UtilitySurface;
        space: SpaceState;
        downloads: Downloads | null;
        /** The window's search, which every Space's list shares until the list changes. */
        searchText: string;
        onSearchText: (text: string) => void;
        filter: UtilityFilter;
        onFilter: (filter: UtilityFilter) => void;
        onOpenHistory: (entry: HistoryEntryState) => void;
        onRestored: (tabId: string) => void;
        onClearHistory: () => void;
        onDismiss: () => void;
    } = $props();

    const controller = new UtilityListController(
        untrack(() => session),
        () => surface,
        () => space,
        () => downloads,
        () => searchText,
        (text) => onSearchText(text),
        () => filter,
        (next) => onFilter(next),
        (tabId) => onRestored(tabId),
        () => onClearHistory(),
        () => onDismiss(),
    );
</script>

<!-- The list and its toolbar come and go at once, as the Mac's presentation swaps them. -->
<section class="utility-list" aria-label={surface.title}>
    <div class="utility-toolbar">
        <div class="utility-search">
            <SymbolIcon name="magnifyingglass" size={11} strokeWidth={2.25} class="utility-search-glyph" />
            <!-- svelte-ignore a11y_autofocus -->
            <input
                class="utility-search-input"
                placeholder={surface.searchPrompt}
                aria-label={surface.searchPrompt}
                value={searchText}
                spellcheck={false}
                autofocus
                oninput={(event) => controller.handleSearchInput(event)}
                onkeydown={(event) => controller.handleSearchKeydown(event)}
            />
            {#if controller.hasSearchText}
                <button
                    class="utility-search-clear"
                    aria-label={controller.clearSearchLabel}
                    title={controller.clearSearchLabel}
                    onclick={() => controller.clearSearch()}
                >
                    <SymbolIcon name="xmark.circle.fill" size={13} />
                </button>
            {/if}
        </div>
        <button
            class="utility-filter"
            aria-label={surface.filterLabel}
            {...{ "aria-description": controller.activeFilter.title }}
            title={surface.filterLabel}
            onclick={(event) => controller.openFilterMenu(event.currentTarget)}
        >
            <SymbolIcon name="line.3.horizontal.decrease" size={15} />
        </button>
    </div>
    {#if controller.emptyState}
        <!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
        <div class="utility-empty" onclick={(event) => controller.dismissIfBlank(event)}>
            <SymbolIcon name={controller.emptyState.symbol} size={30} />
            <strong>{controller.emptyState.title}</strong>
            <span>{controller.emptyState.description}</span>
        </div>
    {/if}
    {#if controller.sections.length > 0}
        <!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
        <div class="utility-sections" onclick={(event) => controller.dismissIfBlank(event)}>
            {#each controller.sections as section (section.id)}
                <!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
                <section class="utility-section" onclick={(event) => controller.dismissIfBlank(event)}>
                    <h3 class="utility-section-title">{section.title}</h3>
                    {#each section.rows as row (row.id)}
                        {@const RowComponent = UtilityRowView.of(row.surface).component}
                        <RowComponent
                            {row}
                            {session}
                            {downloads}
                            onRestore={(archived) => void controller.restore(archived)}
                            {onOpenHistory}
                        />
                    {/each}
                </section>
            {/each}
        </div>
    {/if}
</section>
