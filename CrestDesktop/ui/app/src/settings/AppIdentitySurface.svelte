<script lang="ts">
    import type { SettingsRow } from "@crest/contracts";

    import AppIcon from "../shell/AppIcon.svelte";

    /** About's app identity row, which the core leaves to the platform (`SettingsSurface.appIdentity`). */
    let { row }: { row: SettingsRow } = $props();
</script>

<div class="settings-row settings-about">
    <AppIcon size={56} />
    <div>
        <div class="settings-about-name">{row.title}</div>
        <div class="settings-about-version">Version {__CREST_VERSION__}</div>
    </div>
</div>
