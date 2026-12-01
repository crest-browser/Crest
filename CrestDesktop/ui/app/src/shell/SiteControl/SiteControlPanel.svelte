<script lang="ts">
    import { untrack } from "svelte";

    import { SiteControlLabel } from "@crest/contracts";
    import { glyphs } from "@crest/design";

    import { Presence } from "../../animation/Presence";
    import { Button } from "../../settings/controls";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { SiteExtensionsSection } from "../ExtensionActions";
    import { SurfaceFocus } from "../SurfaceFocus";
    import Permissions from "./Permissions.svelte";
    import SiteBlocking from "./SiteBlocking.svelte";
    import { SiteControlPanelModel, type SiteControlPanelSource } from "./SiteControlPanelModel.svelte";
    import SiteControlQrPage from "./SiteControlQrPage.svelte";
    import SitePermissionRequest from "./SitePermissionRequest.svelte";

    let source: SiteControlPanelSource = $props();
    const model = untrack(() => new SiteControlPanelModel(source));
    const reader = $derived(source.reader?.state);
</script>

{#if model.content}
    {@const content = model.content}
    {@const waiting = model.waiting}
    {@const arrow = model.arrow}
    {@const qrLink = source.popover.qrLink}
    <div
        bind:this={model.element}
        class="site-control-panel"
        role={waiting ? "alertdialog" : "dialog"}
        aria-label={waiting?.title ?? SiteControlLabel.controls.text}
        {@attach SurfaceFocus.hold(false)}
        tabindex="-1"
        style:--site-control-left={model.leftOffset}
        style:--site-control-top={model.topOffset}
        style:--site-control-width="{model.preferredWidth}px"
        style:transform-origin={arrow?.origin}
        transition:Presence.surface|global={model.presence}
    >
        {#if arrow}
            <svg
                class="site-control-arrow"
                width="28"
                height="11"
                viewBox="0 0 28 11"
                style:left={arrow.left}
                style:top={arrow.top}
                style:bottom={arrow.bottom}
                style:transform={arrow.transform}
                aria-hidden="true"
            >
                <path
                    d="M0 11c4 0 6.5-1.6 8.6-3.7l3.6-3.6a2.5 2.5 0 0 1 3.6 0l3.6 3.6C21.5 9.4 24 11 28 11z"
                    fill="currentColor"
                />
            </svg>
        {/if}
        <div class="site-control-frame" style:height={model.pageHeight}>
            {#if qrLink}
                <div class="site-control-content subpage" transition:Presence.surface={model.subpagePresence}>
                    <SiteControlQrPage
                        link={qrLink}
                        host={content.host}
                        onBack={() => model.showControls()}
                        onCopy={() => model.actions.copyLink(qrLink)}
                    />
                </div>
            {:else}
                <div
                    class="site-control-content"
                    bind:offsetHeight={model.rootHeight}
                    transition:Presence.surface={model.rootPresence}
                >
                    <div class="site-control-header">
                        <span class="site-control-title">{content.heading}</span>
                        {#if content.host}<span class="site-control-host">{content.host}</span>{/if}
                    </div>
                    {#if waiting}
                        {#key waiting.promptId}
                            <SitePermissionRequest {waiting} />
                        {/key}
                    {/if}
                    <div class="site-control-scroll">
                        {#if model.shownNotice}
                            {@const shownNotice = model.shownNotice}
                            {@const cue = shownNotice.presentation}
                            <div class="site-popup-notice" role="group" aria-label={cue.title}>
                                <span class="site-popup-title">
                                    <SymbolIcon name={cue.symbol} role={glyphs.row} />
                                    {cue.title}
                                </span>
                                <span class="site-popup-guidance">{cue.guidance}</span>
                                {#if cue.allowTitle}
                                    <Button
                                        classes="setup-button primary site-popup-allow"
                                        label={cue.allowAccessibilityTitle ?? undefined}
                                        title={cue.allowHint ?? undefined}
                                        onClick={() => model.actions.allow(shownNotice)}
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
                                        onClick={() => model.actions.press(button, content.target)}
                                    >
                                        {#if button.control.symbol}<SymbolIcon
                                                name={button.control.symbol}
                                                role={glyphs.row}
                                            />{/if}
                                    </Button>
                                {/each}
                            </div>
                        {/if}
                        {#if reader?.canToggle}
                            <div class="site-control-actions">
                                <button
                                    type="button"
                                    class="site-control-action labelled"
                                    aria-pressed={reader.isActive}
                                    onclick={() => source.reader?.toggle()}
                                >
                                    <SymbolIcon name={reader.symbol} role={glyphs.row} />
                                    <span>{reader.siteControlsTitle}</span>
                                    <span class="site-reader-status">{reader.siteControlsStatus}</span>
                                </button>
                            </div>
                        {/if}
                        {#if model.showsExtensions}
                            <SiteExtensionsSection
                                session={source.session}
                                menus={source.menus}
                                space={source.space}
                                pageId={content.target.pageId}
                                pageKey="{String(content.target.documents)}|{source.page.live.url ?? ''}|{source.page
                                    .live.title}"
                                prepared={source.popover.preparedExtensions}
                                hasInstall={!!content.install}
                                onRun={(run) => model.actions.runExtension(run)}
                                onManage={() => model.actions.manage()}
                            />
                            {#if content.install}
                                {@const offer = content.install}
                                <Button
                                    classes="site-control-action labelled"
                                    onClick={() => model.actions.install(offer)}
                                >
                                    <SymbolIcon name="plus.app" role={glyphs.row} />
                                    <span>{offer.title}</span>
                                </Button>
                            {/if}
                        {/if}
                        {#if model.showsConnection}
                            {@const connection = content.connection}
                            <div class="site-control-divider"></div>
                            <div class="site-security">
                                {#if connection.originName}
                                    <span class="site-security-origin">{connection.originName}</span>
                                {/if}
                                <span class={["site-security-label", connection.tone?.name ?? "quiet"]}>
                                    <SymbolIcon name={connection.symbol} role={glyphs.row} />
                                    {connection.title}
                                </span>
                                {#if connection.reviewTitle}
                                    <Button classes="site-security-review" onClick={() => model.actions.review()}>
                                        <SymbolIcon name="checkmark.seal" role={glyphs.row} />
                                        {connection.reviewTitle}
                                    </Button>
                                {/if}
                                {#if connection.detail}<span class="site-security-detail">
                                        {connection.detail}
                                    </span>{/if}
                            </div>
                        {/if}
                        {#if content.connection.originName}
                            {#if content.blocking}
                                {@const blocking = content.blocking}
                                <SiteBlocking
                                    reading={blocking}
                                    onToggle={() => void model.actions.block(blocking, content.target)}
                                />
                            {/if}
                            <div class="site-control-divider"></div>
                            <Permissions
                                panel={model}
                                rows={content.permissions}
                                expanded={model.permissionsExpanded}
                                onToggle={() => model.togglePermissions()}
                            />
                        {/if}
                        {#if content.dataActions.length > 0}
                            <div class="site-control-divider"></div>
                            <div class="site-control-actions">
                                {#each content.dataActions as row (row.request.category.name)}
                                    <Button
                                        classes="site-control-action labelled"
                                        onClick={() => void model.actions.clear(row)}
                                    >
                                        {#if row.symbol}<SymbolIcon name={row.symbol} role={glyphs.row} />{/if}
                                        <span>{row.title}</span>
                                    </Button>
                                {/each}
                            </div>
                        {/if}
                    </div>
                </div>
            {/if}
        </div>
    </div>
{/if}
