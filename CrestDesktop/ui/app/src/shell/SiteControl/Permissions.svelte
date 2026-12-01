<script lang="ts">
    import { type PanelPermissionReading, SiteControlLabel } from "@crest/contracts";
    import { glyphs } from "@crest/design";

    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { SiteControlPanelModel } from "./SiteControlPanelModel.svelte";

    /** The site's saved decisions with the menu the core offers for each one. */
    let {
        panel,
        rows,
        expanded,
        onToggle,
    }: {
        panel: SiteControlPanelModel;
        rows: readonly PanelPermissionReading[];
        expanded: boolean;
        onToggle: () => void;
    } = $props();
</script>

<div class="site-permissions">
    <button type="button" class="site-permissions-toggle" aria-expanded={expanded} onclick={onToggle}>
        <span>{SiteControlLabel.permissions.text}</span>
        <SymbolIcon name={expanded ? "chevron.down" : "chevron.right"} role={glyphs.badge} />
    </button>
    {#if expanded}
        {#each rows as row (row.permission.name)}
            <div class="site-permission">
                <span class="site-permission-label">
                    <SymbolIcon name={row.permission.symbol} role={glyphs.row} />
                    {row.permission.title}
                </span>
                <button
                    type="button"
                    class="site-permission-choice"
                    aria-label={row.accessibilityTitle}
                    onclick={(event) => panel.openPermissionMenu(event.currentTarget, row.menu)}
                >
                    {row.selection}
                    <SymbolIcon name="chevron.down" role={glyphs.badge} />
                </button>
            </div>
        {/each}
    {/if}
</div>
