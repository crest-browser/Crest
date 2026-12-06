<script lang="ts">
    import type { UtilityListModel } from "../UtilityListModel.svelte";
    import { LibraryBlankStateModel } from "./LibraryBlankStateModel.svelte";
    import { LibraryText } from "./LibraryText";
    import "./library.css";

    /**
     * The Library while its rows are being prepared, as the Mac's
     * BrowserUtilityListBlankState: blank at first, then a shimmer running
     * down the list. A click on it puts the Library away.
     */
    let { list }: { list: UtilityListModel } = $props();

    const model = new LibraryBlankStateModel();
</script>

<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
<div
    class="library-blank"
    aria-busy="true"
    data-testid="library-loading"
    onclick={(event) => list.dismissIfBlank(event)}
>
    {#if model.showsShimmer}
        <div
            class="library-shimmer"
            aria-hidden="true"
            style:animation-duration={model.shimmerDuration}
            style:--library-shimmer-peak={model.shimmerPeak}
        ></div>
        <span class="library-loading-label" role="status">{LibraryText.loading}</span>
    {/if}
</div>
