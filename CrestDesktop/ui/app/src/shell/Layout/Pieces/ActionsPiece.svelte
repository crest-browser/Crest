<script lang="ts">
    import { RovingFocus } from "../../RovingFocus";
    import { LayoutButtonRegistry } from "../LayoutButtonRegistry";
    import type { LayoutPieceProps } from "../LayoutPieceProps";

    /** A button, or up to four that stand together. */
    let { piece, pieces }: LayoutPieceProps = $props();

    const commands = $derived((piece.actions?.cells ?? []).flatMap((cell) => cell.command ?? []));
</script>

<div
    class="layout-actions"
    role={commands.length > 1 ? "toolbar" : undefined}
    {@attach commands.length > 1 && RovingFocus.toolbar.attach()}
>
    {#each commands as command (command.name)}
        {@const Button = LayoutButtonRegistry.of(command)}
        {#if Button}<Button {command} {pieces} />{/if}
    {/each}
</div>
