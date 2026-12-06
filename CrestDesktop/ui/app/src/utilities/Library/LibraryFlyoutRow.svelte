<script lang="ts">
    import type { DownloadUtilityRow } from "@crest/contracts";

    import { DownloadRowModel } from "../../shell/DownloadsPanel/DownloadRowModel.svelte";
    import DownloadRowText from "../../shell/DownloadsPanel/DownloadRowText.svelte";
    import { DownloadRowWidth } from "../../shell/DownloadsPanel/DownloadRowWidth.svelte";
    import DownloadThumbnail from "./DownloadThumbnail.svelte";
    import { DownloadThumbnailStyle } from "./DownloadThumbnailStyle";
    import type { LibraryCornerState } from "./LibraryCornerState.svelte";

    /**
     * A download in the Library button's list, as the Mac's
     * BrowserSidebarLibraryFlyoutRow: its picture whole at 40, its name and
     * what it is doing. A finished file's row opens the file. A file that rose
     * out of the pile keeps its picture's place free, since the piled file
     * itself lands there above the list.
     */
    let { row, corner }: { row: DownloadUtilityRow; corner: LibraryCornerState } = $props();

    const width = new DownloadRowWidth();
    const model = $derived(corner.rowMenus && new DownloadRowModel(row.presentation, corner.rowMenus, width));
</script>

{#snippet label()}
    <span class="library-flyout-place" aria-hidden="true" {@attach (node) => corner.attachPlace(row.id, node)}>
        {#if !corner.isPiled(row)}
            <span class="library-flyout-picture" style:opacity={corner.flyout.carriedId === row.id ? 0 : undefined}>
                <DownloadThumbnail
                    presentation={row.presentation}
                    downloads={corner.downloads}
                    style={DownloadThumbnailStyle.pile}
                />
            </span>
        {/if}
    </span>
    {#if model}<DownloadRowText {model} />{/if}
{/snippet}

{#if row.presentation.download.phase.isComplete && row.presentation.download.destination}
    <button
        type="button"
        class="library-flyout-row"
        data-library-flyout-row
        aria-label={row.presentation.accessibilityLabel}
        {...{ "aria-description": row.presentation.accessibilitySummary }}
        {@attach (element) => width.observe(element)}
        onclick={() => corner.openFile(row.id)}
    >
        {@render label()}
    </button>
{:else}
    <div
        class="library-flyout-row"
        data-library-flyout-row
        aria-label={row.presentation.accessibilityLabel}
        {...{ "aria-description": row.presentation.accessibilitySummary }}
        {@attach (element) => width.observe(element)}
    >
        {@render label()}
    </div>
{/if}
