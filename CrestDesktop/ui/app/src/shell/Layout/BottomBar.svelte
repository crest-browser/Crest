<script lang="ts">
    import type { LayoutPieces } from "./LayoutPieces.svelte";
    import LayoutRowView from "./LayoutRowView.svelte";

    /** The layout's bar along the window's bottom, beside a sidebar that reaches it. */
    let { pieces }: { pieces: LayoutPieces } = $props();

    const bar = $derived(pieces.layout.bottom);
</script>

{#if bar}
    <footer
        class="layout-bar bottom-bar"
        aria-label={bar.edge.title}
        style:left="{bar.startInset}px"
        style:right="{bar.endInset}px"
        style:height="{bar.frame.height}px"
    >
        {#each bar.rows as row (row.id)}
            <LayoutRowView {row} {pieces} />
        {/each}
    </footer>
{/if}
