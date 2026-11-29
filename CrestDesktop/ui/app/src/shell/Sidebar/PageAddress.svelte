<script lang="ts">
    import { untrack } from "svelte";

    import type { PageState, PermissionAsked, SpaceState, TabState } from "@crest/contracts";

    import type { Session } from "../../boot";
    import type { Browsing } from "../../browsing";
    import { isLocked } from "../../spaces/space-access";
    import { coreState, useCoreVersion } from "../../use-core";
    import { blockedPopups, useBlockedPopups } from "../blocked-popups";
    import type { CoreMenuPresenter } from "../ContextMenu/CoreMenuPresenter";
    import PermissionPrompt from "../prompts/PermissionPrompt.svelte";
    import { useCertificates } from "../site-control.svelte";
    import { SiteControlPanel } from "../SiteControl";
    import { WindowCommands } from "../WindowCommands";
    import AddressField from "./AddressField.svelte";

    let {
        session,
        menus,
        browsing,
        space,
        page,
        tab,
        permission,
        focused = true,
        activate,
    }: {
        session: Session;
        /** The window's menus, which Site Controls' open on. */
        menus: CoreMenuPresenter;
        browsing: Browsing;
        space: SpaceState;
        page: PageState | null;
        tab: TabState | undefined;
        permission: PermissionAsked | null;
        focused?: boolean;
        activate?: () => void;
    } = $props();

    const shownLocked = $derived((useCoreVersion(session), isLocked(session.core, space)));
    // Site Controls act for the shown page while it has an address, and go
    // with the Space or the page they opened for, as the Mac's popover does.
    const siteControlPage = $derived(!shownLocked && page?.live.url ? page : null);
    const certificates = useCertificates(() => ({ session, page: siteControlPage }));
    const popupNotice = $derived.by(() => {
        const popups = useBlockedPopups();
        return siteControlPage ? popups.notice(siteControlPage.id) : null;
    });
    let siteControlsOpen = $state(false);
    const closeSiteControls = () => {
        siteControlsOpen = false;
    };
    // Site Controls go with the Space or the page they opened for, by their ids
    // alone, so a change the core makes to either leaves them open.
    const spaceId = $derived(space.id);
    const siteControlPageId = $derived(siteControlPage?.id ?? null);
    $effect(() => {
        void spaceId;
        void siteControlPageId;
        untrack(closeSiteControls);
    });

    $effect(() => {
        if (!focused) untrack(closeSiteControls);
    });
    const live = $derived(shownLocked ? undefined : page?.live);
    const tabUrl = $derived(tab?.url ?? "");
    // A live site's controls: its lock, which opens its certificate, and Site Controls.
    const addressSite = $derived(
        siteControlPage
            ? {
                  secure: siteControlPage.live.security.isSecure,
                  certificate: certificates.current.length > 0,
                  reviewCertificate: () => void session.shell?.certificate(certificates.current),
                  open: siteControlsOpen,
                  notice: popupNotice,
                  toggle: () => {
                      siteControlsOpen = !siteControlsOpen;
                  },
              }
            : null,
    );
</script>

<AddressField
    space={space.id}
    {focused}
    activate={activate ?? (() => WindowCommands.of(session)?.palette.openLocation(null))}
    displayAddress={shownLocked ? null : (live?.displayAddress ?? tab?.displayAddress ?? null)}
    address={shownLocked ? "" : (live?.address ?? live?.url ?? tabUrl)}
    site={addressSite}
    secure={live ? live.security.isSecure : !shownLocked && tabUrl.toLowerCase().startsWith("https:")}
    resident={!!page}
    loading={!!live?.isLoading}
    accent="var(--chrome-accent)"
/>
<PermissionPrompt {session} asked={shownLocked ? null : permission} spaceName={space.settings.name} />
{#if siteControlPage && siteControlsOpen && !permission}
    <SiteControlPanel
        {session}
        {menus}
        {browsing}
        page={siteControlPage}
        {space}
        isPrivate={coreState(session).workspaces.get(session.workspaceId)?.kind.isPrivate ?? false}
        certificates={certificates.current}
        notice={popupNotice}
        onAllowPopups={() =>
            void blockedPopups.allow(session.core, {
                pageId: siteControlPage.id,
                spaceId: siteControlPage.spaceId,
                url: siteControlPage.live.url,
            })}
        onClose={closeSiteControls}
    />
{/if}
