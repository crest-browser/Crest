<script lang="ts">
    import type { Snippet } from "svelte";

    import { LibrarySlideModel } from "./LibrarySlideModel.svelte";

    /**
     * A sidebar page's tabs and its Library side by side on one strip, as the
     * Mac's SpaceSidebarContent lays them: the strip slides between them as
     * the Library opens and closes, and the pane that is leaving takes
     * nothing.
     */
    let {
        opens,
        live,
        tabs,
        library,
    }: {
        /** Whether the Library takes the place of the page's tabs. */
        opens: boolean;
        /** Whether this is the page the window shows, which slides; a page beside it settles. */
        live: boolean;
        tabs: Snippet;
        library: Snippet;
    } = $props();

    const model = new LibrarySlideModel({
        get opens() {
            return opens;
        },
        get live() {
            return live;
        },
    });
</script>

<div class="library-slide">
    <div bind:this={model.track} class="library-slide-track" style:--library-lane={model.lane}>
        {#if model.holdsTabs}
            <div class="library-slide-lane" inert={model.opens}>{@render tabs()}</div>
        {/if}
        {#if model.holdsLibrary}
            <div class="library-slide-lane library" inert={!model.opens}>{@render library()}</div>
        {/if}
    </div>
</div>

<style>
    /* The strip spans the page edge to edge, past its gutters, and clips
       there as the page strip does; each pane keeps the page's gutters and gap. */
    .library-slide {
        position: relative;
        flex: 1;
        min-height: 0;
        margin-inline: calc(-1 * var(--crest-space-small));
        overflow: clip;
    }

    .library-slide-track {
        position: absolute;
        inset: 0;
        transform: translateX(calc(var(--library-lane) * -100%));
    }

    .library-slide-track:dir(rtl) {
        transform: translateX(calc(var(--library-lane) * 100%));
    }

    .library-slide-lane {
        position: absolute;
        inset-block: 0;
        inset-inline-start: 0;
        width: 100%;
        display: flex;
        flex-direction: column;
        gap: var(--crest-space-small);
        padding-inline: var(--crest-space-small);
    }

    .library-slide-lane.library {
        inset-inline-start: 100%;
    }
</style>
