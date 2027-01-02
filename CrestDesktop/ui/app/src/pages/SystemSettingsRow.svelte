<script lang="ts">
    import type { SettingsRow } from "@crest/contracts";

    import { Button, Toggle } from "../settings/controls";

    let {
        row,
        activate,
        toggle,
    }: { row: SettingsRow; activate: () => void; toggle?: { checked: boolean; enabled: boolean } } = $props();
</script>

{#if toggle}
    <Toggle title={row.title} checked={toggle.checked} disabled={!toggle.enabled} onChange={activate} />
{:else}
    <div class="settings-row"><Button onClick={activate}>{row.title}…</Button></div>
{/if}
