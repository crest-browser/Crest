<script lang="ts">
    import { type PanelPermissionReading } from "@crest/contracts";
    import { glyphs } from "@crest/design";

    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { SiteControlPanelModel } from "./SiteControlPanelModel.svelte";

    /** The site's saved decisions with the menu the core offers for each one. */
    let {
        panel,
        rows,
    }: {
        panel: Pick<SiteControlPanelModel, "openPermissionMenu">;
        rows: readonly PanelPermissionReading[];
    } = $props();
</script>

<div class="site-control-card rows">
    {#each rows as row (row.permission.name)}
        <div class="site-control-row site-permission">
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
</div>
