<script lang="ts">
    import type { LayoutPieceProps } from "./LayoutPieceProps";
    import { LayoutPieceRegistry } from "./LayoutPieceRegistry";
    import "./layout.css";

    /** One piece of the window's layout, in the room the core sizes it. */
    let { piece, form, pieces, measure }: LayoutPieceProps = $props();

    const Drawn = $derived(LayoutPieceRegistry.of(piece));
    const sizing = $derived(pieces.sizing(piece, form));
</script>

<div
    class={["layout-piece", form.name, sizing?.growsAcross && "grows", sizing?.leastWidth && "gives-way"]}
    data-layout-piece={piece.kind.name}
    {@attach measure}
    style:width={sizing?.fixedWidth ? `${sizing.fixedWidth}px` : null}
    style:min-width={sizing?.leastWidth ? `${sizing.leastWidth}px` : null}
    style:height={form.isAcross && sizing?.fixedHeight ? `${sizing.fixedHeight}px` : null}
>
    {#if Drawn}<Drawn {piece} {form} {pieces} />{/if}
</div>
