<script lang="ts">
    import { LayoutForm } from "@crest/contracts";
    import type { ShellTransport } from "@crest/core-client";

    import WindowControls from "../WindowControls.svelte";
    import type { LayoutPieces } from "./LayoutPieces.svelte";
    import LayoutPieceView from "./LayoutPieceView.svelte";
    import LayoutRowView from "./LayoutRowView.svelte";

    /**
     * The strip along the window's top, beside a sidebar that reaches it: the
     * layout's top bar, or without one the band that keeps the window's own
     * buttons clear of the page and leads with what the sidebar put away lends
     * it. It moves the window and ends in the window's buttons, flush with the
     * corner as every Windows window's are.
     */
    let { shell, pieces }: { shell: ShellTransport | null; pieces: LayoutPieces } = $props();

    const { layout } = $derived(pieces);
</script>

<header class="title-bar" style:left="{layout.titleBarStart}px" style:height="{layout.titleBarHeight}px">
    {#if layout.top}
        <div class="layout-bar" style:margin-inline-end="{layout.top.endInset}px">
            {#each layout.top.rows as row (row.id)}
                <LayoutRowView {row} {pieces} />
            {/each}
        </div>
    {:else}
        <div class="title-bar-leading">
            {#each layout.buttons?.band?.lead ?? [] as piece (piece.id)}
                <LayoutPieceView {piece} form={LayoutForm.row} {pieces} />
            {/each}
        </div>
    {/if}
    {#if shell}<WindowControls {shell} height={layout.buttons?.frame.height ?? 0} />{/if}
</header>
