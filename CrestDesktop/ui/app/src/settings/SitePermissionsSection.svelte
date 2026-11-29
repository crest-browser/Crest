<script lang="ts">
    import type { SpaceState } from "@crest/contracts";

    import type { Session } from "../boot";
    import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
    import { WindowQuestions } from "../shell/questions/WindowQuestions.svelte";
    import { useCoreVersion } from "../use-core";
    import { Button, Group, Row } from "./controls";
    import SitePermissionRow from "./SitePermissionRow.svelte";
    import { SitePermissionsReset } from "./SitePermissionsReset";

    /** BrowserSavedSitePermissionSection: each choice the Space saved for a site, which a menu changes or forgets. */
    let {
        session,
        menus,
        space,
        shared,
    }: { session: Session; menus: CoreMenuPresenter; space: SpaceState; shared: boolean } = $props();

    const records = $derived((useCoreVersion(session), session.core.state.sitePermissions.get(space.id) ?? []));
</script>

<Group title="Site permissions">
    {#if records.length === 0}
        <Row>{#snippet title()}<span class="settings-secondary-text">No saved permissions</span>{/snippet}</Row>
    {:else}
        {#each records as record (record.id)}
            <SitePermissionRow {menus} {record} />
        {/each}
        <div class="settings-row settings-actions-row">
            <span class="settings-actions-status"></span>
            <Button
                destructive
                onClick={() => WindowQuestions.of(session)?.ask(new SitePermissionsReset(session, space, shared))}
            >
                Reset All…
            </Button>
        </div>
    {/if}
</Group>
