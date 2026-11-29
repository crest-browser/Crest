<script lang="ts">
    import { type SiteOrigin, SitePermission, SitePermissionDecision, SitePermissionMenu } from "@crest/contracts";

    import type { Session } from "../../boot";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { CoreMenuPresenter } from "../ContextMenu/CoreMenuPresenter";
    import { permissionTitle, useSiteDecisions } from "../site-control.svelte";

    /**
     * The site's permissions in this Space, as the Mac's disclosure lists them,
     * open where it first appears: each says the choice that answers it, and
     * opens the core's menu to ask, allow or block (`SitePermissionMenu`).
     */
    let {
        session,
        menus,
        spaceId,
        origin,
        expanded,
        onToggle,
    }: {
        session: Session;
        menus: CoreMenuPresenter;
        spaceId: string;
        origin: SiteOrigin;
        expanded: boolean;
        onToggle: () => void;
    } = $props();

    const decisions = useSiteDecisions(() => ({ session, spaceId, origin }));
</script>

<div class="site-permissions">
    <button type="button" class="site-permissions-toggle" aria-expanded={expanded} onclick={onToggle}>
        <span>Permissions</span>
        <SymbolIcon name={expanded ? "chevron.down" : "chevron.right"} size={9} />
    </button>
    {#if expanded}
        {#each SitePermission.all as permission (permission.name)}
            {@const decision = decisions.current?.get(permission.name) ?? SitePermissionDecision.ask}
            <div class="site-permission">
                <span class="site-permission-label">
                    <SymbolIcon name={permission.symbol} size={12} />
                    {permission.title}
                </span>
                <button
                    type="button"
                    class="site-permission-choice"
                    aria-label="{permission.title}: {permissionTitle(permission, decision)}"
                    onclick={(event) =>
                        menus.openBelow(event.currentTarget, SitePermissionMenu({ spaceId, origin, permission }))}
                >
                    {permissionTitle(permission, decision)}
                    <SymbolIcon name="chevron.down" size={8} strokeWidth={3} />
                </button>
            </div>
        {/each}
    {/if}
</div>
