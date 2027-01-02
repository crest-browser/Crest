<script lang="ts">
    import { PromptLabel, SettingsLabel, type SettingsRow } from "@crest/contracts";

    import { Button, Switch } from "./controls";
    import type { SpaceLockSwitch } from "./SpaceLockSwitch.svelte";

    type Lock = Pick<SpaceLockSwitch, "title" | "isOn" | "isUpdating" | "isDisabled" | "toggle"> &
        Partial<Pick<SpaceLockSwitch, "unavailableText" | "cancel">>;

    /** A Space's lock (`SettingsSurface.spaceLock`), as the Mac's BrowserSpaceAccessPolicySection. */
    let { row, lock }: { row: SettingsRow; lock: Lock } = $props();

    const id = $props.id();
</script>

<div class="settings-row" data-testid={row.item.accessibilityIdentifier ?? undefined}>
    <div class="settings-row-text">
        <span class="settings-row-title"><label for={id}>{lock.title}</label></span>
        {#if lock.isUpdating}
            <span class="settings-row-subtitle">{SettingsLabel.updatingSpaceProtection.text}</span>
        {:else if lock.unavailableText}
            <span class="settings-row-subtitle">{lock.unavailableText}</span>
        {/if}
    </div>
    <div class="settings-row-control">
        {#if lock.isUpdating && lock.cancel}
            <Button onClick={() => lock.cancel?.()}>{PromptLabel.cancel.text}</Button>
        {/if}
        <Switch
            {id}
            label={lock.title}
            checked={lock.isOn}
            disabled={!row.isEnabled || lock.isDisabled}
            onChange={() => lock.toggle()}
        />
    </div>
</div>
