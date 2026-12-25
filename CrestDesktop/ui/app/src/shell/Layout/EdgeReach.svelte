<script lang="ts">
    import type { LayoutEdge } from "@crest/contracts";

    import type { EdgeReveal } from "./EdgeReveal.svelte";

    /** The strip along a window's edge whose touch brings out the bar hiding there. */
    let { edge, reveal }: { edge: LayoutEdge; reveal: EdgeReveal } = $props();
</script>

{#if reveal.isConcealed}
    <div
        class={["edge-reach", edge.name]}
        style:height="{reveal.reachDepth}px"
        aria-hidden="true"
        onpointerenter={() => reveal.reach()}
        onclick={() => reveal.hold()}
    ></div>
{/if}
