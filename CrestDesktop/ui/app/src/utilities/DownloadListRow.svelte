<script lang="ts">
    import type { DownloadUtilityRow } from "@crest/contracts";

    import type { Downloads } from "../Downloads.svelte";
    import { DownloadRow } from "../shell/DownloadsPanel";

    /**
     * One download's row in the sidebar's Downloads list, drawn by DownloadRow
     * from the core's DownloadUtilityRow while the window has its downloads.
     */
    let { row, downloads }: { row: DownloadUtilityRow; downloads: Downloads | null } = $props();
</script>

{#if downloads}
    <div class="utility-row-download">
        <DownloadRow presentation={row.presentation} {downloads} />
    </div>
{/if}
