<script lang="ts">
    import { SidebarChromeLabel } from "@crest/contracts";

    import SymbolIcon from "../SymbolIcon.svelte";
    import { SidebarScrollAffordanceModel } from "./SidebarScrollAffordanceModel.svelte";

    /**
     * SidebarScrollAffordance on a pointer shell: the tab list hides its own
     * scroll bar, shows a thin indicator at its trailing edge only while it
     * scrolls, and, while rows run past its bottom and it rests, a round
     * "Show more tabs" button over its bottom edge that scrolls most of a page
     * further. A lift in flight hides the button.
     */
    let { dragging }: { dragging: boolean } = $props();

    const affordance = new SidebarScrollAffordanceModel();
    const showsBubble = $derived(affordance.showsBubble(dragging));
</script>

<div bind:this={affordance.layer} class="sidebar-scroll-affordance" aria-hidden={!showsBubble || undefined}>
    <span
        class={`sidebar-scroll-indicator${affordance.showsIndicator ? " shows" : ""}`}
        style:height="{affordance.thumbHeight}px"
        style:transform="translateY({affordance.thumbOffset}px)"
    ></span>
    <button
        type="button"
        class={`sidebar-more-tabs${showsBubble ? " shows" : ""}`}
        aria-label={SidebarChromeLabel.showMoreTabs.text}
        data-testid="sidebar-more-tabs"
        tabindex={showsBubble ? 0 : -1}
        onclick={() => affordance.scrollDown()}
    >
        <span class="sidebar-more-tabs-bubble"><SymbolIcon name="arrow.down" size={11} strokeWidth={2.5} /></span>
    </button>
</div>
