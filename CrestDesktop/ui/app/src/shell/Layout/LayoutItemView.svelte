<script lang="ts">
    import type { LayoutForm, LayoutItem } from "@crest/contracts";

    import { LayoutItems } from "./LayoutItems";
    import type { LayoutPieces } from "./LayoutPieces.svelte";
    import LayoutPieceView from "./LayoutPieceView.svelte";
    import LayoutRowView from "./LayoutRowView.svelte";

    /** One item of an edge: a row, or a piece as wide as a side. A rail stands a row's pieces under one another. */
    let { item, form, pieces }: { item: LayoutItem; form: LayoutForm; pieces: LayoutPieces } = $props();

    const row = $derived(form.isRail ? null : LayoutItems.row(item));
</script>

{#if row}
    <LayoutRowView {row} {pieces} />
{:else}
    {#each LayoutItems.pieces([item]) as piece (piece.id)}
        <LayoutPieceView {piece} {form} {pieces} />
    {/each}
{/if}
