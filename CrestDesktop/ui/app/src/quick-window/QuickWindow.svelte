<script lang="ts">
    import { untrack } from "svelte";

    import { PeekLabel, ShortcutCommand } from "@crest/contracts";

    import { CommandPalette } from "../palette/CommandPalette";
    import type { Session } from "../Session";
    import type { MenuLayer } from "../shell/ContextMenu/MenuLayer.svelte";
    import EmbeddedPage from "../shell/EmbeddedPage.svelte";
    import NavigationButtons from "../shell/NavigationButtons.svelte";
    import Notices from "../shell/Notices.svelte";
    import PageFailureView from "../shell/PageFailure/PageFailureView.svelte";
    import ShareSourcePicker from "../shell/ScreenSharing/ShareSourcePicker.svelte";
    import AddressField from "../shell/Sidebar/AddressField.svelte";
    import { SpaceBanner } from "../shell/SpaceBanner";
    import { SurfaceFocus } from "../shell/SurfaceFocus";
    import WindowControls from "../shell/WindowControls.svelte";
    import { SpaceIdentityIcon } from "../spaces/SpaceIdentity";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { QuickWindowModel } from "./QuickWindowModel.svelte";

    /**
     * A Quick Window, as the Mac's `BrowserQuickWindowWindowSurface`: one page
     * of a Space in a compact window over its Space's colours, its bar holding
     * the page's navigation, its address and Open In, and the window's buttons.
     */
    let { session, menuLayer }: { session: Session; menuLayer: MenuLayer } = $props();

    const model = new QuickWindowModel(
        untrack(() => session),
        untrack(() => menuLayer),
    );
    const space = $derived(model.space);
    const palette = $derived(model.palette.model);
</script>

<div
    class="quick-window"
    role="dialog"
    aria-label={ShortcutCommand.newQuickWindow.title}
    tabindex="-1"
    {@attach SurfaceFocus.hold(false)}
    class:reads-light={model.readsLight}
    class:reads-dark={!model.readsLight}
    style:--chrome-accent={model.accent}
    onpointerdown={() => model.recordActivity()}
    onkeydown={() => model.recordActivity()}
>
    <SpaceBanner spaces={model.backdropSpaces} spaceId={space?.id ?? ""} paints={session.paints} />
    <header class="quick-bar">
        <NavigationButtons
            browsing={model.browsing}
            menus={model.menus}
            windowId={session.shellWindowId}
            page={model.page}
        />
        <div class="quick-address page-address-host">
            <AddressField
                space={model.spaceId}
                address={model.address}
                displayAddress={model.displayAddress}
                route={model.displayAddress?.route ?? null}
                oneLine={false}
                site={null}
                reader={model.readerControl}
                secure={model.secure}
                resident={!!model.page}
                loading={model.loading}
                progress={model.progress}
                accent="var(--chrome-accent)"
                activate={() => model.palette.toggle()}
            />
        </div>
        <div
            class="quick-destination peek-destination"
            class:reads-light={model.destinationReadsLight}
            style:--peek-tint={model.destinationTint}
        >
            <button
                class="peek-open-in"
                aria-label={PeekLabel.openIn.text}
                {...{ "aria-description": model.destination }}
                title={model.destinationHelp}
                disabled={!model.canKeep}
                onclick={() => model.keepHere()}
            >
                {#if space}
                    <SpaceIdentityIcon
                        symbol={space.settings.symbol}
                        branding={space.settings.look}
                        paint={space.settings.paint}
                        size={18}
                    />
                {:else}
                    <SymbolIcon name="eyeglasses" size={16} />
                {/if}
                <span>{PeekLabel.openIn.text}</span>
            </button>
            {#if space}
                <span class="peek-destination-separator" aria-hidden="true"></span>
                <button
                    class="peek-destination-menu"
                    aria-haspopup="menu"
                    aria-label={PeekLabel.chooseDestinationSpace.text}
                    {...{ "aria-description": model.destination }}
                    title={PeekLabel.openInAnotherSpace.text}
                    disabled={!model.canKeep}
                    onclick={(event) => model.chooseDestination(event.currentTarget)}
                >
                    <SymbolIcon name="chevron.down" size={12} strokeWidth={2.6} />
                </button>
            {/if}
        </div>
        <WindowControls shell={model.shell} />
    </header>
    <div class="quick-page" bind:this={model.pageHost}>
        {#if !model.failureReplacesPage}
            <EmbeddedPage {session} pageId={model.pageId} passive={false} />
        {/if}
        {#if model.failure}
            <PageFailureView subject={model.failure} passive={false} />
        {/if}
        {#if model.shareSources.offer}
            {#key model.shareSources.offer.shareId}
                <ShareSourcePicker
                    {session}
                    sources={model.shareSources}
                    offer={model.shareSources.offer}
                    shownPageId={() => model.pageId}
                />
            {/key}
        {/if}
    </div>
    <div class="quick-overlay">
        <Notices shell={model.shell} core={session.core} />
    </div>
    {#if palette}
        <CommandPalette
            model={palette}
            morph={model.palette.morph}
            bindings={session.state.shortcuts?.bindings ?? []}
            tabs={space?.tabs ?? []}
        />
    {/if}
</div>

<style>
    /* The window's bar over its Space's colours moves the window, as the Mac's
       Quick Window background does; only what can be pressed takes no part. */
    .quick-window {
        position: relative;
        /* The Space's backdrop lies beneath the window's parts, never beneath the document's ground. */
        isolation: isolate;
        display: grid;
        grid-template-rows: 44px minmax(0, 1fr);
        height: 100%;
        overflow: hidden;
        color: var(--fg);
        -webkit-app-region: drag;
    }

    .quick-bar {
        position: relative;
        z-index: 2;
        display: flex;
        align-items: center;
        gap: 4px;
        min-width: 0;
        padding-inline-start: var(--crest-space-small);
    }

    .quick-bar :global(button) {
        -webkit-app-region: no-drag;
    }

    .quick-address {
        flex: 1 1 160px;
        min-width: 0;
    }

    .quick-destination {
        flex: 0 1 auto;
        height: 30px;
        box-shadow: none;
        -webkit-app-region: no-drag;
    }

    .quick-destination :global(.peek-open-in) {
        padding-inline: var(--crest-space-medium) var(--crest-space-small);
    }

    .quick-destination :global(.peek-destination-menu) {
        width: 30px;
    }

    .quick-destination :global(button:disabled) {
        opacity: 0.5;
    }

    .quick-page {
        position: relative;
        z-index: 1;
        margin: 0 6px 6px;
        overflow: hidden;
        border-radius: var(--crest-radius-card);
        -webkit-app-region: no-drag;
    }

    .quick-overlay {
        position: absolute;
        inset: 0;
        z-index: 3;
        pointer-events: none;
        -webkit-app-region: initial;
    }
</style>
