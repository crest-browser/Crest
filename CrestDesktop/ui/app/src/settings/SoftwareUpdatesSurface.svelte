<script lang="ts">
    import type { SettingsRow } from "@crest/contracts";

    import SoftwareUpdateGroup from "./SoftwareUpdateGroup.svelte";

    /** About's software updates rows, which the core leaves to the platform (`SettingsSurface.softwareUpdates`). */
    let { row: _row }: { row: SettingsRow } = $props();
</script>

<SoftwareUpdateGroup />
