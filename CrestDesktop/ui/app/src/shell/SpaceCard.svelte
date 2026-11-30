<script lang="ts" module>
    export type { CardHost } from "./SpaceCardModel.svelte";
</script>

<script lang="ts">
    import type { PageState, SpaceState } from "@crest/contracts";

    import GettingStartedView from "../guide/GettingStartedView.svelte";
    import SettingsView from "../settings/SettingsView.svelte";
    import FindBar from "./FindBar.svelte";
    import PageCard from "./PageCard.svelte";
    import type { ColumnCard } from "./PageColumns.svelte";
    import { type CardHost, SpaceCardModel } from "./SpaceCardModel.svelte";
    import StartPage from "./StartPage.svelte";

    /**
     * One card of the cards a window shows, as the Mac's BrowserSplitCardView:
     * what the core presents for its own tab, focused or not, with the page's
     * find bar and the questions it asks.
     */
    let {
        host,
        space,
        tabId,
        pages,
        passive,
        card,
    }: {
        host: CardHost;
        space: SpaceState;
        tabId: string;
        pages: readonly PageState[];
        passive: boolean;
        card: ColumnCard;
    } = $props();

    const model = new SpaceCardModel({
        get host() {
            return host;
        },
        get space() {
            return space;
        },
        get tabId() {
            return tabId;
        },
        get pages() {
            return pages;
        },
        get passive() {
            return passive;
        },
        get card() {
            return card;
        },
    });
</script>

{#snippet nativeContent()}
    {#if model.drawsSettings}
        <SettingsView session={host.session} menus={host.menus} {tabId} spaces={host.spaces} shownSpace={space} />
    {/if}
    {#if model.showsGettingStarted}
        {#if passive}
            <div class="getting-started" aria-hidden="true"></div>
        {:else}
            <GettingStartedView session={host.session} menuLayer={host.menuLayer} {tabId} />
        {/if}
    {/if}
    {#if model.showsUnknownNativeView}
        <div class="native-unknown">
            <h2>{model.unsupportedNativeTitle}</h2>
            <p>{model.unsupportedNativeDescription}</p>
        </div>
    {/if}
{/snippet}

{#snippet startPage()}
    <StartPage
        palette={model.palette}
        isPrivate={host.isPrivate}
        bindings={model.startPageBindings}
        tabs={model.startPageTabs}
        obscured={host.obscured}
        takesFocus={model.startPageTakesFocus}
    />
{/snippet}

<PageCard
    session={host.session}
    pageId={model.pageId}
    {passive}
    focused={card.focused}
    transition={card.transition}
    startPage={model.showsNative ? nativeContent : model.showsStartPage ? startPage : null}
>
    {#if model.findSession}
        <FindBar session={model.findSession} />
    {/if}
</PageCard>
