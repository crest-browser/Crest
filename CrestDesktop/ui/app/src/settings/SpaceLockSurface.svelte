<script lang="ts">
    import type { SettingsRow } from "@crest/contracts";

    import { Switch } from "./controls";
    import type { SpaceLockSwitch } from "./SpaceLockSwitch.svelte";

    /** A Space's lock (`SettingsSurface.spaceLock`), as the Mac's BrowserSpaceAccessPolicySection. */
    let { row, lock }: { row: SettingsRow; lock: SpaceLockSwitch } = $props();

    const id = $props.id();
</script>

<div class="settings-row" data-testid={row.item.accessibilityIdentifier ?? undefined}>
    <div class="settings-row-text">
        <span class="settings-row-title"><label for={id}>{lock.title}</label></span>
        {#if lock.isUpdating}<span class="settings-row-subtitle">{lock.updatingText}</span>{/if}
    </div>
    <div class="settings-row-control">
        <Switch
            {id}
            label={lock.title}
            checked={lock.isOn}
            disabled={!row.isEnabled || lock.isUpdating}
            onChange={() => lock.toggle()}
        />
    </div>
</div>
