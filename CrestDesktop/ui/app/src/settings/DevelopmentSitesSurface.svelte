<script lang="ts">
    import { untrack } from "svelte";

    import type { SettingsRow } from "@crest/contracts";

    import { CommandTooltip } from "../keys/CommandTooltip.svelte";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { Button, Row } from "./controls";
    import { DevelopmentSitesModel } from "./DevelopmentSitesModel.svelte";
    import type { SettingsPageModel } from "./SettingsPageModel";

    /** The sites a person names as development work and the field that adds another (`SettingsSurface.developmentSites`). */
    let { row, page }: { row: SettingsRow; page: SettingsPageModel } = $props();

    const sites = new DevelopmentSitesModel(untrack(() => page));
</script>

<Row title={row.title} subtitle={row.subtitle ?? undefined} testId={row.item.accessibilityIdentifier} />
{#each sites.hosts as host (host)}
    <div class="settings-row">
        <span class="settings-row-title settings-truncates">{host}</span>
        <button
            type="button"
            class="settings-icon-button"
            disabled={!row.isEnabled}
            aria-label={sites.removeLabel(host)}
            onclick={() => sites.remove(host)}
            {@attach CommandTooltip.of(() => ({ title: sites.removeLabel(host) }))}
        >
            <SymbolIcon name="minus.circle" size={15} />
        </button>
    </div>
{/each}
<div class="settings-row">
    <span class="settings-text-field">
        <input
            value={sites.address}
            placeholder={sites.placeholder}
            aria-label={sites.addressLabel}
            disabled={!row.isEnabled}
            spellcheck={false}
            autocapitalize="off"
            autocorrect="off"
            inputmode="url"
            oninput={(event) => sites.setAddress(event.currentTarget.value)}
            onkeydown={(event) => sites.onKeyDown(event)}
        />
    </span>
    <Button disabled={!row.isEnabled || !sites.canAdd} onClick={() => void sites.add()}>
        {sites.addTitle}
    </Button>
</div>
{#if sites.addError}
    <div class="settings-row"><span class="settings-actions-status">{sites.addError}</span></div>
{/if}
