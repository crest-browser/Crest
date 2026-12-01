<script lang="ts">
    import type { SettingsRow } from "@crest/contracts";

    import SymbolIcon from "../SymbolIcon.svelte";
    import { Button } from "./controls";
    import type { DataPortabilityModel } from "./DataPortabilityModel.svelte";

    let { row, files }: { row: SettingsRow; files: DataPortabilityModel } = $props();
</script>

{#each files.actions as action (action.tag)}
    <div class="settings-row">
        <Button disabled={files.isBusy || !row.isEnabled} onClick={() => void files.run(action)}>{action.title}</Button>
    </div>
{/each}
<div class="settings-row" role="status">
    {#if files.progressMessage}
        <span class="settings-progress" aria-hidden="true"></span>
        <span class="settings-secondary-text settings-truncates">{files.progressMessage}</span>
    {:else if files.status}
        <span class="settings-actions-status" class:failed={files.status.failed} title={files.status.text}>
            <SymbolIcon name={files.status.symbol} size={12} />
            <span class="settings-truncates">{files.status.text}</span>
        </span>
    {/if}
</div>

<style>
    .settings-actions-status {
        min-width: 0;
    }

    .failed {
        color: var(--danger);
    }
</style>
