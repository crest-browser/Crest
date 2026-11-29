<script lang="ts">
    import { DownloadRow } from "../shell/DownloadsPanel";
    import type { UtilityRowProps } from "./UtilityRowView";

    /**
     * One download row in the sidebar's Downloads list, delegating presentation
     * to DownloadRow when the shell's Downloads coordinator is attached.
     */
    let { row, downloads }: UtilityRowProps = $props();
</script>

{#if row.download && downloads}
    <div class="utility-row-download">
        <DownloadRow presentation={row.download} {downloads} />
    </div>
{/if}
