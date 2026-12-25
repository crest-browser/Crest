<script lang="ts">
    import { LayoutForm, type LayoutRow } from "@crest/contracts";

    import { LayoutItems } from "./LayoutItems";
    import type { LayoutPieces } from "./LayoutPieces.svelte";
    import LayoutPieceView from "./LayoutPieceView.svelte";

    /**
     * A row of pieces across a bar or a side, each as wide as its units or its
     * control, those that grow sharing what is left, as the Mac's
     * `BrowserLayoutRow`. The room between them moves the window.
     */
    let { row, pieces }: { row: LayoutRow; pieces: LayoutPieces } = $props();
</script>

<div class="layout-row">
    {#each LayoutItems.pieces(row.items) as piece (piece.id)}
        <LayoutPieceView {piece} form={LayoutForm.row} {pieces} />
    {/each}
</div>
