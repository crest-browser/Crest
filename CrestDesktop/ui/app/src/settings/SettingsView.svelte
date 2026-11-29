<script lang="ts" module>
    import { SettingsDestination } from "@crest/contracts";

    import type { SpacePageTab } from "./SpacePage.svelte";

    /** What Settings shows: one of its pages, or a Space's page. */
    export type SettingsSelection =
        | { readonly kind: "page"; readonly destination: SettingsDestination }
        | { readonly kind: "space"; readonly spaceId: string; readonly tab?: SpacePageTab };

    /**
     * What one Settings tab keeps while it stays open, as the Mac's
     * BrowserSettingsTabState: the page it shows, the tab a Space's page shows
     * as the selection moves between Spaces, the last request it took, and
     * where each page was scrolled.
     */
    interface SettingsTabState {
        selection: SettingsSelection;
        spaceTab: SpacePageTab;
        taken: number;
        readonly scrolls: Map<string, number>;
    }

    const tabStates = new Map<string, SettingsTabState>();

    function tabState(tabId: string): SettingsTabState {
        let state = tabStates.get(tabId);
        if (!state) {
            state = {
                selection: { kind: "page", destination: SettingsDestination.general },
                spaceTab: "appearance",
                taken: 0,
                scrolls: new Map(),
            };
            tabStates.set(tabId, state);
        }
        return state;
    }

    /**
     * The Chromium build the window runs, as its engine credits name it: the
     * full version where the browser tells it, which the user agent string
     * shortens.
     */
    function useEngineCredit(): { readonly current: string | null } {
        const short = /Chrome\/([\d.]+)/.exec(navigator.userAgent)?.[1] ?? null;
        let full = $state<string | null>(null);
        $effect(() => {
            const data = (
                navigator as Navigator & {
                    userAgentData?: {
                        getHighEntropyValues(
                            hints: string[],
                        ): Promise<{ fullVersionList?: { brand: string; version: string }[] }>;
                    };
                }
            ).userAgentData;
            void data
                ?.getHighEntropyValues(["fullVersionList"])
                .then((values) => {
                    const chromium = values.fullVersionList?.find(
                        (entry) => entry.brand === "Chromium" || entry.brand === "Google Chrome",
                    );
                    if (chromium) full = chromium.version;
                })
                .catch(() => {});
        });
        return {
            get current() {
                const version = full ?? short;
                return version ? `Chromium ${version}` : null;
            },
        };
    }
</script>

<script lang="ts">
    import { untrack } from "svelte";

    import { CreateSpace, ReorderSpaces, type SpaceState } from "@crest/contracts";

    import type { Session } from "../boot";
    import { residentNativeTabs } from "../native-tabs";
    import AppIcon from "../shell/AppIcon.svelte";
    import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
    import { SpaceIdentityIcon } from "../spaces/SpaceIdentity";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { keptScroll } from "./controls";
    import FeatureFlagsPane from "./FeatureFlagsPane.svelte";
    import SettingsPane from "./panes.svelte";
    import { send } from "./preferences.svelte";
    import { SettingsGlyphTint } from "./SettingsGlyphTint";
    import { SettingsNavigation } from "./SettingsNavigation.svelte";
    import SettingsPage from "./SettingsPage.svelte";
    import { SettingsPageModel } from "./SettingsPageModel.svelte";
    import { SettingsSearch } from "./SettingsSearch";
    import SpacePage, { movedOrder } from "./SpacePage.svelte";
    import { WindowSettings } from "./WindowSettings";
    import "./settings.css";

    /**
     * The Mac's BrowserSettingsView, the Settings tab's content: a 224-wide
     * sidebar with the build, a search field, Settings' pages and the Spaces,
     * then the chosen page, its title over one centred column of grouped
     * settings. A page the core describes changes once the core has
     * answered for it, the page shown staying whole until then
     * (`SettingsNavigation`), and Settings shows once its first page is in.
     */
    let {
        session,
        menus,
        tabId,
        spaces,
        shownSpace,
    }: {
        session: Session;
        /** The window's menus, which Settings' own open on. */
        menus: CoreMenuPresenter;
        /** The Settings tab, whose page and scroll positions stay while it does. */
        tabId: string;
        spaces: readonly SpaceState[];
        /** The Space the window shows, whose Settings tab this is. */
        shownSpace: SpaceState;
    } = $props();

    const kept = $derived(tabState(tabId));
    const navigation = new SettingsNavigation(
        untrack(() => session),
        untrack(() => tabId),
        untrack(() => kept),
    );
    const selection = $derived(navigation.selection);
    let search = $state("");
    const query = $derived(new SettingsSearch(search));
    const destinations = untrack(() => session.settingsCatalog);
    // The tab holds Settings while its state lives, so its row reads loaded;
    // a closed Settings tab's state goes with it.
    $effect(() => {
        residentNativeTabs.add(tabId);
    });
    $effect(() => {
        const open = new Set(spaces.flatMap((space) => space.tabs.map((tab) => tab.id)));
        for (const id of tabStates.keys()) {
            if (open.has(id)) continue;
            tabStates.delete(id);
            residentNativeTabs.delete(id);
        }
    });
    // A Space that left goes back to General.
    const selectedSpace = $derived.by(() => {
        const shown = selection;
        return shown.kind === "space" ? spaces.find((space) => space.id === shown.spaceId) : undefined;
    });
    $effect(() => {
        if (selection.kind === "space" && !selectedSpace)
            untrack(() => navigation.show({ kind: "page", destination: SettingsDestination.general }));
    });
    const offersFlags = $derived(destinations.offers(SettingsDestination.featureFlags));
    let arranging = $state(false);
    async function addSpace() {
        const spaceId = crypto.randomUUID();
        try {
            await session.core.send(
                CreateSpace({ workspaceId: session.workspaceId, windowId: session.windowId, spaceId }),
            );
            WindowSettings.of(session)?.openSpaceAppearance(spaceId);
        } catch {
            /* The core can refuse a Space in this window. */
        }
    }
    function moveSpace(id: string, step: number) {
        const order = movedOrder(spaces, id, step);
        if (order) send(session, ReorderSpaces({ workspaceId: session.workspaceId, spaceIds: order }));
    }
    const leading = $derived(destinations.leading(query));
    const trailing = $derived(destinations.trailing(query));
    const listedSpaces = $derived(spaces.filter((space) => query.findsSpace(space.settings.name)));
    const credit = useEngineCredit();
</script>

{#snippet pageRow(destination: SettingsDestination)}
    {@const selected =
        selection.kind === "page" &&
        (selection.destination === destination || selection.destination.parent === destination)}
    <button
        type="button"
        class={["settings-nav-row", selected && "selected"]}
        aria-current={selected || undefined}
        onclick={() => navigation.show({ kind: "page", destination })}
    >
        <span
            class="settings-nav-symbol"
            style:--nav-tint={SettingsGlyphTint.of(destination.color, session.appearance.readsDark)}
        >
            <SymbolIcon name={destination.symbol} size={18} strokeWidth={2.4} />
        </span>
        <span class="settings-nav-title">{destination.navigationTitle}</span>
    </button>
{/snippet}

{#if navigation.isReady}
    <div class="settings" data-testid="settings">
        <aside class="settings-sidebar" aria-label="Settings">
            <div class="settings-build">
                <AppIcon size={40} />
                <div>
                    <div class="settings-build-name">Crest Browser</div>
                    <div class="settings-build-detail">Version {__CREST_VERSION__}</div>
                    {#if credit.current}<div class="settings-build-detail">{credit.current}</div>{/if}
                </div>
            </div>
            <div class="settings-search">
                <SymbolIcon name="magnifyingglass" size={13} />
                <input bind:value={search} placeholder="Search settings" aria-label="Search settings" />
                {#if search}
                    <button type="button" aria-label="Clear" onclick={() => (search = "")}>
                        <SymbolIcon name="xmark.circle.fill" size={13} />
                    </button>
                {/if}
            </div>
            <nav class="settings-nav">
                {#each leading as destination (destination.tag)}{@render pageRow(destination)}{/each}
                {#if listedSpaces.length > 0}
                    <div class="settings-nav-heading">
                        <span>Spaces</span>
                        {#if query.isEmpty}
                            <button
                                type="button"
                                class="settings-icon-button"
                                aria-label={arranging ? "Done arranging Spaces" : "Arrange Spaces"}
                                aria-pressed={arranging}
                                onclick={() => (arranging = !arranging)}
                            >
                                <SymbolIcon name={arranging ? "checkmark" : "pencil"} size={12} />
                            </button>
                            <button
                                type="button"
                                class="settings-icon-button"
                                aria-label="Add Space"
                                onclick={addSpace}
                            >
                                <SymbolIcon name="plus" size={12} />
                            </button>
                        {/if}
                    </div>
                    {#each listedSpaces as space (space.id)}
                        {@const selected = selection.kind === "space" && selection.spaceId === space.id}
                        {@const sub = space.membership?.primaryId && space.membership.primaryId !== space.id}
                        <div class="settings-space-order">
                            <button
                                type="button"
                                class={["settings-nav-row space", selected && "selected", sub && "sub"]}
                                aria-current={selected || undefined}
                                onclick={() => navigation.show({ kind: "space", spaceId: space.id })}
                            >
                                <span class="settings-nav-symbol">
                                    <SpaceIdentityIcon
                                        symbol={space.settings.symbol}
                                        branding={space.settings.look}
                                        paint={space.settings.paint}
                                        size={18}
                                    />
                                </span>
                                <span class="settings-nav-title">{space.settings.name || "Untitled Space"}</span>
                                {#if space.settings.requiresAuthentication}<SymbolIcon
                                        name="lock.fill"
                                        size={10}
                                        class="settings-nav-lock"
                                    />{/if}
                            </button>
                            {#if arranging && query.isEmpty}
                                <button
                                    type="button"
                                    class="settings-icon-button"
                                    aria-label={`Move ${space.settings.name} up`}
                                    disabled={!movedOrder(spaces, space.id, -1)}
                                    onclick={() => moveSpace(space.id, -1)}
                                >
                                    <SymbolIcon name="arrow.up" size={12} />
                                </button>
                                <button
                                    type="button"
                                    class="settings-icon-button"
                                    aria-label={`Move ${space.settings.name} down`}
                                    disabled={!movedOrder(spaces, space.id, 1)}
                                    onclick={() => moveSpace(space.id, 1)}
                                >
                                    <SymbolIcon name="arrow.down" size={12} />
                                </button>
                            {/if}
                        </div>
                    {/each}
                {/if}
                {#if trailing.length > 0}<div class="settings-nav-gap"></div>{/if}
                {#each trailing as destination (destination.tag)}{@render pageRow(destination)}{/each}
            </nav>
        </aside>
        <div class="settings-divider"></div>
        <main class="settings-page">
            {#if selection.kind === "page"}
                {@const parent = selection.destination.parent}
                <header class="settings-page-header">
                    {#if parent}
                        <button
                            class="settings-icon-button"
                            aria-label={`Back to ${parent.title}`}
                            onclick={() => navigation.show({ kind: "page", destination: parent })}
                        >
                            <SymbolIcon name="chevron.left" size={16} />
                        </button>
                    {/if}
                    <h2>{selection.destination.title}</h2>
                </header>
                {#if selection.destination === SettingsDestination.featureFlags}
                    <FeatureFlagsPane {session} {menus} {spaces} {shownSpace} />
                {:else}
                    {#key selection.destination}
                        <div class="settings-scroll" {...keptScroll(kept.scrolls, selection.destination.name)}>
                            <div class="settings-column">
                                {#if SettingsPageModel.describes(selection.destination)}
                                    <SettingsPage
                                        {session}
                                        {menus}
                                        destination={selection.destination}
                                        prepared={navigation.preparedPage}
                                    />
                                {:else}
                                    <SettingsPane
                                        destination={selection.destination}
                                        {session}
                                        {menus}
                                        {spaces}
                                        {shownSpace}
                                        onFlags={offersFlags
                                            ? () =>
                                                  navigation.show({
                                                      kind: "page",
                                                      destination: SettingsDestination.featureFlags,
                                                  })
                                            : undefined}
                                    />
                                {/if}
                            </div>
                        </div>
                    {/key}
                {/if}
            {:else if selectedSpace}
                <SpacePage
                    {session}
                    {menus}
                    space={selectedSpace}
                    {spaces}
                    scrolls={kept.scrolls}
                    tabs={destinations.spaceTabs}
                    tab={navigation.spaceTab}
                    onOpenSpace={(spaceId) => navigation.show({ kind: "space", spaceId })}
                    onTab={(next) => navigation.showSpaceTab(next)}
                />
            {/if}
        </main>
    </div>
{/if}
