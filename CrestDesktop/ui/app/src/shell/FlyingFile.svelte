<script lang="ts" module>
    export type { FlightPath } from "./FlyingFileModel.svelte";
</script>

<script lang="ts">
    import { untrack } from "svelte";

    import SymbolIcon from "../SymbolIcon.svelte";
    import { type FlightPath, FlyingFileModel } from "./FlyingFileModel.svelte";

    /**
     * BrowserMacDownloadFlightIcon: the file comes up in a beat, then flies along
     * a quadratic arc lifted above both ends by a third of the way, up to 140,
     * shrinking to a third, and fades in the last tenth of the way.
     */
    let { path, onLanded }: { path: FlightPath; onLanded: () => void } = $props();

    const model = new FlyingFileModel(
        untrack(() => path),
        {
            landed() {
                onLanded();
            },
        },
    );
</script>

<div class="flying-file" aria-hidden="true" style:transform={model.transform} style:opacity={model.opacity}>
    <SymbolIcon name="doc.fill" size={28} />
</div>
