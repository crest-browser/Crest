<script lang="ts">
    import type { DownloadUtilityRow } from "@crest/contracts";

    import type { Downloads } from "../Downloads.svelte";
    import { DownloadRow } from "../shell/DownloadsPanel";
    import type { DownloadRowMenus } from "../shell/DownloadsPanel/DownloadRowMenus";
    import DownloadThumbnail from "./Library/DownloadThumbnail.svelte";
    import { DownloadThumbnailStyle } from "./Library/DownloadThumbnailStyle";

    /**
     * One download's row in the sidebar's Downloads list, drawn by DownloadRow
     * from the core's DownloadUtilityRow while the window has its downloads,
     * a finished file's picture whole at 32, as the Mac's row style.
     */
    let { row, downloads, menus }: { row: DownloadUtilityRow; downloads: Downloads | null; menus: DownloadRowMenus } =
        $props();
</script>

{#if downloads}
    <div class="utility-row-download">
        <DownloadRow presentation={row.presentation} {menus}>
            {#snippet picture()}
                <DownloadThumbnail presentation={row.presentation} {downloads} style={DownloadThumbnailStyle.row} />
            {/snippet}
        </DownloadRow>
    </div>
{/if}
