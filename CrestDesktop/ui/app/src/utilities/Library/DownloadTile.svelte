<script lang="ts">
    import type { DownloadUtilityRow } from "@crest/contracts";

    import type { Downloads } from "../../Downloads.svelte";
    import { ChromeButtonPress } from "../../shell/ChromeButtonPress";
    import type { DownloadRowMenus } from "../../shell/DownloadsPanel/DownloadRowMenus";
    import { DownloadRowModel } from "../../shell/DownloadsPanel/DownloadRowModel.svelte";
    import { DownloadRowWidth } from "../../shell/DownloadsPanel/DownloadRowWidth.svelte";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import DownloadThumbnail from "./DownloadThumbnail.svelte";
    import LibraryTileLabel from "./LibraryTileLabel.svelte";

    /**
     * A download as a Library tile, as the Mac's BrowserUtilityDownloadTile:
     * the file as it looks once finished, which it opens, its progress while
     * it arrives, and at its corner the control that pauses, resumes or
     * retries it. Its menu is the download row's.
     */
    let { row, downloads, menus }: { row: DownloadUtilityRow; downloads: Downloads | null; menus: DownloadRowMenus } =
        $props();

    const width = new DownloadRowWidth();
    const model = $derived(new DownloadRowModel(row.presentation, menus, width));
</script>

{#snippet label()}
    <LibraryTileLabel title={model.download.filename} subtitle={row.tileSubtitle}>
        {#snippet picture()}
            <DownloadThumbnail presentation={row.presentation} {downloads} />
        {/snippet}
    </LibraryTileLabel>
{/snippet}

<!-- svelte-ignore a11y_no_static_element_interactions -->
<div class="library-tile-download" oncontextmenu={(event) => model.openContextMenu(event)}>
    {#if row.presentation.primaryDestination}
        <button
            type="button"
            class="chrome-button library-tile"
            aria-label={row.presentation.primaryDestination.title}
            {...{ "aria-description": model.download.filename }}
            onclick={() => model.openPrimary()}
            {@attach ChromeButtonPress.surface}
        >
            {@render label()}
        </button>
    {:else}
        <div class="library-tile" role="group" aria-label={model.download.filename}>{@render label()}</div>
    {/if}
    {#if !model.download.phase.isComplete && model.showsPrimaryActionButton}
        <button
            type="button"
            class="chrome-button library-tile-action"
            aria-label={row.presentation.primaryAction.title}
            title={row.presentation.primaryAction.title}
            onclick={() => model.runPrimaryAction()}
            {@attach ChromeButtonPress.surface}
        >
            <SymbolIcon name={row.presentation.primaryAction.symbol} size={14} />
        </button>
    {/if}
</div>
