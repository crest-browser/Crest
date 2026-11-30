<script lang="ts">
    import type { DownloadState } from "@crest/contracts";

    import SymbolIcon from "../SymbolIcon.svelte";
    import { DefaultMotion } from "./DefaultMotion";
    import { DownloadFlightsModel } from "./DownloadFlightsModel.svelte";
    import FlyingFile from "./FlyingFile.svelte";

    /**
     * The Mac's download feedback: a download that starts in the window in use
     * flies as a file from the page into the sidebar's lists button, on an arc,
     * shrinking as it goes, and the button takes it in. Where the button isn't on
     * show, or under Reduce Motion, "Download started" says so instead.
     */
    let {
        downloads,
        profileId,
        shows,
    }: {
        downloads: readonly DownloadState[];
        /** The profile of the Space the window shows, whose downloads it answers for. */
        profileId: string | null;
        /** Whether the window may show feedback: in use, with no palette over it. */
        shows: boolean;
    } = $props();

    const model = new DownloadFlightsModel({
        get downloads() {
            return downloads;
        },
        get profileId() {
            return profileId;
        },
        get shows() {
            return shows;
        },
    });
</script>

<!-- The flights are only drawn; "Download started" is told. -->
<div class="download-flights">
    {#each model.flights as flight (flight.id)}
        {#if flight.path}
            <FlyingFile path={flight.path} onLanded={() => model.land(flight.id)} />
        {/if}
    {/each}
    {#if model.announcing}
        <div
            class="download-started"
            role="status"
            style:bottom="{model.bottom}px"
            in:DefaultMotion.transition={{ pose: { opacity: 0, y: 8 } }}
        >
            <SymbolIcon name="arrow.down.circle" size={17} />
            {model.startedLabel}
        </div>
    {/if}
</div>
