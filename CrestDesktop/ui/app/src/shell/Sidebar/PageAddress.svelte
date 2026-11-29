<script lang="ts">
    import { untrack } from "svelte";

    import type { PageState, PermissionAsked, SpaceState, TabState } from "@crest/contracts";

    import type { Session } from "../../boot";
    import type { Browsing } from "../../browsing";
    import { isLocked } from "../../spaces/space-access";
    import { useCoreVersion } from "../../use-core";
    import { blockedPopups } from "../blocked-popups";
    import type { CoreMenuPresenter } from "../ContextMenu/CoreMenuPresenter";
    import PermissionPrompt from "../prompts/PermissionPrompt.svelte";
    import { SiteControlPanel } from "../SiteControl";
    import { SiteControlsPopover } from "../SiteControl/SiteControlsPopover.svelte";
    import { WindowCommands } from "../WindowCommands";
    import AddressField from "./AddressField.svelte";

    let {
        session,
        menus,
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
    const siteControlPage = $derived(
        !shownLocked && (page?.live.url || page?.siteControlDocument?.isErrorPage) ? page : null,
    );
    const canOpenSiteControls = $derived(focused && !permission && !!siteControlPage);
    const popover = untrack(
        () =>
            new SiteControlsPopover(session, {
                get page() {
                    return siteControlPage;
                },
                get canOpen() {
                    return canOpenSiteControls;
                },
            }),
    );
    const popupNotice = $derived(siteControlPage ? blockedPopups.notice(session.core, siteControlPage.id) : null);
    const live = $derived(shownLocked ? undefined : page?.live);
    const tabUrl = $derived(tab?.url ?? "");
    const addressSite = $derived(
        siteControlPage
            ? {
                  connection: popover.reading,
                  reviewCertificate: () => popover.certificate.review(),
                  open: !!popover.prepared,
                  notice: popupNotice?.presentation ?? null,
                  toggle: () => popover.toggle(),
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
{#if siteControlPage && popover.prepared && !permission}
    <SiteControlPanel {session} {menus} {space} {popover} page={siteControlPage} notice={popupNotice} />
{/if}
