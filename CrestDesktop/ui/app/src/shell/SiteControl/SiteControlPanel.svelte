<script lang="ts">
    import { untrack } from "svelte";

    import { type PageState, SiteControlLabel, type SpaceState } from "@crest/contracts";
    import { entranceScale, motion as tokens } from "@crest/design";

    import type { Session } from "../../boot";
    import { CoreAnswer } from "../../core/CoreAnswer.svelte";
    import { presence } from "../../motion";
    import { Button } from "../../settings/controls";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { PagePopupNotice } from "../blocked-popups";
    import type { CoreMenuPresenter } from "../ContextMenu/CoreMenuPresenter";
    import { SiteExtensionsSection } from "../ExtensionActions";
    import Permissions from "./Permissions.svelte";
    import SiteBlocking from "./SiteBlocking.svelte";
    import { SiteControlPanelActions } from "./SiteControlPanelActions";
    import type { SiteControlsPopover } from "./SiteControlsPopover.svelte";
    import SitePermissionRequest from "./SitePermissionRequest.svelte";

    /** The connection, site actions and permission rows the core prepared for this window. */
    let {
        session,
        menus,
        space,
        page,
        notice,
        popover,
    }: {
        session: Session;
        menus: CoreMenuPresenter;
        space: SpaceState;
        page: PageState;
        notice: PagePopupNotice | null;
        popover: SiteControlsPopover;
    } = $props();

    const answer = untrack(() => new CoreAnswer(session, () => popover.question(), popover.prepared));
    const actions = untrack(() => new SiteControlPanelActions(session, popover));
    const content = $derived(
        !answer.refusal && answer.current && popover.canShow(answer.current) ? answer.current : null,
    );
    // What waits under the header, the most urgent first, as the Mac's SiteControlsWaitingItem chooses it (lines 37-45).
    const waiting = $derived(popover.waiting);
    const shownNotice = $derived(waiting ? null : notice);

    let panel = $state<HTMLDivElement>();
    let arrowX = $state<number | null>(null);
    let permissionsExpanded = $state(true);

    $effect(() => {
        const element = panel;
        const area = element?.offsetParent;
        const trigger = area?.querySelector(".site-control-trigger");
        if (!element || !area || !trigger) return;
        const bounds = trigger.getBoundingClientRect();
        arrowX = bounds.left + bounds.width / 2 - area.getBoundingClientRect().left - element.offsetLeft;
        if (popover.takesFocus) element.focus();
    });

    $effect(() => {
        const away = (event: PointerEvent) => {
            const target = event.target as Element | null;
            if (menus.showsMenu || target?.closest(".site-control-panel, .site-control-trigger")) return;
            popover.close();
        };
        const escape = (event: KeyboardEvent) => {
            if (event.key === "Escape" && !menus.showsMenu) popover.close();
        };
        window.addEventListener("pointerdown", away, true);
        window.addEventListener("keydown", escape);
        return () => {
            window.removeEventListener("pointerdown", away, true);
            window.removeEventListener("keydown", escape);
        };
    });
</script>

{#if content}
    <div
        bind:this={panel}
        class="site-control-panel"
        role="dialog"
        aria-label={SiteControlLabel.controls.text}
        tabindex="-1"
        style:--arrow-x={arrowX === null ? undefined : `${arrowX}px`}
        in:presence|global={{ pose: { opacity: 0, y: -6, scale: entranceScale }, timing: tokens.floatingPane }}
    >
        <svg class="site-control-arrow" width="28" height="11" viewBox="0 0 28 11" aria-hidden="true">
            <path
                d="M0 11c4 0 6.5-1.6 8.6-3.7l3.6-3.6a2.5 2.5 0 0 1 3.6 0l3.6 3.6C21.5 9.4 24 11 28 11z"
                fill="currentColor"
            />
        </svg>
        <div class="site-control-scroll">
            <div class="site-control-content">
                <div class="site-control-header">
                    <span class="site-control-title">{content.heading}</span>
                    {#if content.host}<span class="site-control-host">{content.host}</span>{/if}
                </div>
                {#if waiting}
                    <SitePermissionRequest {waiting} />
                {/if}
                {#if shownNotice}
                    {@const cue = shownNotice.presentation}
                    <div class="site-popup-notice" role="group" aria-label={cue.title}>
                        <span class="site-popup-title">
                            <SymbolIcon name={cue.symbol} size={12} />
                            {cue.title}
                        </span>
                        <span class="site-popup-guidance">{cue.guidance}</span>
                        {#if cue.allowTitle}
                            <Button
                                classes="setup-button primary site-popup-allow"
                                label={cue.allowAccessibilityTitle ?? undefined}
                                title={cue.allowHint ?? undefined}
                                onClick={() => actions.allow(shownNotice)}
                            >
                                {cue.allowTitle}
                            </Button>
                        {/if}
                    </div>
                {/if}
                {#if content.actions.length > 0}
                    <div class="site-control-actions">
                        {#each content.actions as button (button.control.title)}
                            <Button
                                classes="site-control-action"
                                label={button.control.title}
                                title={button.control.title}
                                onClick={() => actions.press(button, content.target)}
                            >
                                {#if button.control.symbol}<SymbolIcon name={button.control.symbol} size={13} />{/if}
                            </Button>
                        {/each}
                    </div>
                {/if}
                {#if session.shell && content.showsExtensions}
                    <SiteExtensionsSection
                        {session}
                        {menus}
                        {space}
                        pageId={content.target.pageId}
                        pageKey="{String(content.target.documents)}|{page.live.url ?? ''}|{page.live.title}"
                        prepared={popover.preparedExtensions}
                        hasInstall={!!content.install}
                        onRun={(run) => actions.runExtension(run)}
                        onManage={() => actions.manage()}
                    />
                    {#if content.install}
                        {@const offer = content.install}
                        <Button classes="site-control-action labelled" onClick={() => actions.install(offer)}>
                            <SymbolIcon name="plus.app" size={12} />
                            <span>{offer.title}</span>
                        </Button>
                    {/if}
                {/if}
                {#if content.connection.originName || page.siteControlDocument?.isErrorPage}
                    {@const connection = content.connection}
                    <div class="site-control-divider"></div>
                    <div class="site-security">
                        {#if connection.originName}
                            <span class="site-security-origin">{connection.originName}</span>
                        {/if}
                        <span class={["site-security-label", connection.tone?.name ?? "quiet"]}>
                            <SymbolIcon name={connection.symbol} size={12} />
                            {connection.title}
                        </span>
                        {#if connection.reviewTitle}
                            <Button classes="site-security-review" onClick={() => actions.review()}>
                                <SymbolIcon name="checkmark.seal" size={12} />
                                {connection.reviewTitle}
                            </Button>
                        {/if}
                        {#if connection.detail}<span class="site-security-detail">{connection.detail}</span>{/if}
                    </div>
                {/if}
                {#if content.connection.originName}
                    {#if content.blocking}
                        {@const blocking = content.blocking}
                        <SiteBlocking
                            reading={blocking}
                            onToggle={() => void actions.block(blocking, content.target)}
                        />
                    {/if}
                    <div class="site-control-divider"></div>
                    <Permissions
                        {menus}
                        rows={content.permissions}
                        expanded={permissionsExpanded}
                        onToggle={() => (permissionsExpanded = !permissionsExpanded)}
                    />
                {/if}
                {#if content.dataActions.length > 0}
                    <div class="site-control-divider"></div>
                    <div class="site-control-actions">
                        {#each content.dataActions as row (row.request.category.name)}
                            <Button classes="site-control-action labelled" onClick={() => void actions.clear(row)}>
                                {#if row.symbol}<SymbolIcon name={row.symbol} size={12} />{/if}
                                <span>{row.title}</span>
                            </Button>
                        {/each}
                    </div>
                {/if}
            </div>
        </div>
    </div>
{/if}
