<script lang="ts">
    import { type HistoryEntryState, UtilitySurface } from "@crest/contracts";

    import SymbolIcon from "../../SymbolIcon.svelte";

    /** The record marks on a Library page or file, as the Mac's BrowserLibraryBadge. */
    let { surface, paired = null }: { surface: UtilitySurface; paired?: HistoryEntryState | null } = $props();
</script>

<span class="library-badges">
    {#if paired}
        <span class="library-badge" data-kind={UtilitySurface.history.name} title={UtilitySurface.history.title}>
            <SymbolIcon name={UtilitySurface.history.symbol} size={11} />
        </span>
    {/if}
    <span class="library-badge" data-kind={surface.name} title={surface.title}>
        <SymbolIcon name={surface.symbol} size={11} />
    </span>
</span>
