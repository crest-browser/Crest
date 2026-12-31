<script lang="ts">
    import { untrack } from "svelte";

    import type { SettingsRow } from "@crest/contracts";

    import { CommandTooltip } from "../keys/CommandTooltip.svelte";
    import type { Session } from "../Session";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { BlockingSitesModel } from "./BlockingSitesModel.svelte";
    import { Row } from "./controls";

    /** Sites where Crest blocks nothing (`SettingsSurface.blockingSites`), as the Mac's BrowserBlockingSitesSettingsSection. */
    let { row, session }: { row: SettingsRow; session: Session } = $props();

    const sites = new BlockingSitesModel(untrack(() => session));
</script>

{#if sites.isSearchable}
    <div class="settings-row">
        <span class="settings-search-field settings-row-search">
            <SymbolIcon name="magnifyingglass" size={13} />
            <input
                bind:value={sites.query}
                placeholder={sites.searchPlaceholder}
                aria-label={sites.searchPlaceholder}
                disabled={!row.isEnabled}
            />
        </span>
    </div>
{/if}
{#each sites.matches as site (site.name)}
    <div class="settings-row">
        <span class="settings-row-title settings-truncates">{site.name}</span>
        <button
            type="button"
            class="settings-icon-button"
            disabled={!row.isEnabled}
            aria-label={sites.turnOnLabel(site)}
            onclick={() => sites.turnOnBlocking(site)}
            {@attach CommandTooltip.of(() => ({ title: sites.turnOnLabel(site) }))}
        >
            <SymbolIcon name="shield" size={15} />
        </button>
    </div>
{/each}
{#if sites.emptyNotice}
    <Row>
        {#snippet title()}<span class="settings-secondary-text">{sites.emptyNotice}</span>{/snippet}
    </Row>
{/if}
