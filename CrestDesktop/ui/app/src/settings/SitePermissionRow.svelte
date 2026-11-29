<script lang="ts">
    import { SitePermissionRecordMenu, type SitePermissionRecordState } from "@crest/contracts";

    import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
    import SymbolIcon from "../SymbolIcon.svelte";

    /** BrowserSitePermissionRecordRow: the site, what it may use, and the core's menu of the choice. */
    let { menus, record }: { menus: CoreMenuPresenter; record: SitePermissionRecordState } = $props();

    const label = $derived(record.detail ? `${record.permission.title} (${record.detail})` : record.permission.title);
</script>

<div class="settings-row settings-permission-row">
    <span class="settings-permission-symbol" aria-hidden="true">
        <SymbolIcon name={record.permission.symbol} size={15} />
    </span>
    <div class="settings-row-text">
        <span class="settings-row-title settings-truncates">{record.siteName}</span>
        <span class="settings-row-subtitle settings-truncates">{label}</span>
    </div>
    <button
        type="button"
        class="settings-menu-button"
        aria-label={`${label} for ${record.siteName}`}
        onclick={(event) =>
            menus.openBelow(
                event.currentTarget,
                SitePermissionRecordMenu({ spaceId: record.spaceId, recordId: record.id }),
            )}
    >
        {record.decision.title}
        <SymbolIcon name="chevron.up.chevron.down" size={9} />
    </button>
</div>
