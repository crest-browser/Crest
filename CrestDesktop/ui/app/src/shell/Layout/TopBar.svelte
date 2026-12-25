<script lang="ts">
    import { LayoutEdge, LayoutForm } from "@crest/contracts";
    import type { ShellTransport } from "@crest/core-client";

    import WindowControls from "../WindowControls.svelte";
    import BarGround from "./BarGround.svelte";
    import EdgeReach from "./EdgeReach.svelte";
    import type { EdgeReveal } from "./EdgeReveal.svelte";
    import type { LayoutPieces } from "./LayoutPieces.svelte";
    import LayoutPieceView from "./LayoutPieceView.svelte";
    import LayoutRowView from "./LayoutRowView.svelte";

    /**
     * The strip along the window's top, beside a sidebar that reaches it: the
     * layout's top bar, or without one the band that keeps the window's own
     * buttons clear of the page and leads with what the sidebar put away lends
     * it. It moves the window and ends in the window's buttons, flush with the
     * corner as every Windows window's are. One that hides takes the buttons
     * with it, and slides in over the page.
     */
    let { shell, pieces, reveal }: { shell: ShellTransport | null; pieces: LayoutPieces; reveal: EdgeReveal } =
        $props();

    const { layout } = $derived(pieces);
</script>

<EdgeReach edge={LayoutEdge.top} {reveal} />
<div
    bind:this={reveal.element}
    class={["title-bar", reveal.hides && "hiding-bar", reveal.tracksRetreat && "tracking-retreat"]}
    role="toolbar"
    tabindex="-1"
    aria-label={LayoutEdge.top.title}
    style:left="{layout.titleBarStart}px"
    style:height="{layout.titleBarDepth}px"
    style:translate={reveal.hides ? reveal.translate : null}
    style:transition={reveal.hides ? reveal.transition : null}
    inert={reveal.isConcealed}
    onfocusin={() => reveal.focusMoved()}
    onfocusout={() => reveal.focusMoved()}
    onkeydown={(event) => reveal.keyDown(event)}
>
    {#if reveal.hides}<BarGround {pieces} />{/if}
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
    {#if shell}
        <WindowControls {shell} height={layout.buttons?.frame.height ?? 0} concealed={reveal.isConcealed} />
    {/if}
</div>
