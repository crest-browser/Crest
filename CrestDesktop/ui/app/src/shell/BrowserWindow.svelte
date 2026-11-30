<script lang="ts">
    import { tick, untrack } from "svelte";

    import { type PageState, readEnginePresentation, ShowTab, type SpaceState, WireReader } from "@crest/contracts";
    import { CoreRejection } from "@crest/core-client";

    import type { Session } from "../boot";
    import { css } from "../branding";
    import { Browsing } from "../browsing";
    import { Downloads } from "../Downloads.svelte";
    import { extensions } from "../extensions";
    import { presentationPickup } from "../motion";
    import { CommandPalette } from "../palette/CommandPalette";
    import { WindowSettings } from "../settings/WindowSettings";
    import { SetupLauncher } from "../setup/SetupLauncher.svelte";
    import ArtworkCreditsSheet from "../spaces/ArtworkCreditsSheet.svelte";
    import { pageStills } from "../spaces/PageStills";
    import { spaceAccess } from "../spaces/SpaceAccess";
    import SpaceAccessView from "../spaces/SpaceAccessView.svelte";
    import { SpaceContentStrip } from "../spaces/SpaceContentStrip";
    import { SpaceQuestions } from "../spaces/SpaceQuestions.svelte";
    import { RecentTabHold } from "../switcher/RecentTabHold.svelte";
    import RecentTabSwitcher from "../switcher/RecentTabSwitcher.svelte";
    import { TabPictures } from "../switcher/tab-pictures";
    import { coreState } from "../use-core";
    import { UtilityPresentation } from "../utilities/UtilityPresentation.svelte";
    import { WindowClipboard } from "../WindowClipboard";
    import { blockedPopups } from "./blocked-popups";
    import ChromeButton from "./ChromeButton.svelte";
    import { CoreMenuPresenter } from "./ContextMenu/CoreMenuPresenter";
    import type { MenuLayer } from "./ContextMenu/MenuLayer.svelte";
    import DownloadFlights from "./DownloadFlights.svelte";
    import { HeldModifiers } from "./HeldModifiers.svelte";
    import { HostPages } from "./HostPages";
    import { HostWindow } from "./HostWindow";
    import NavigationButtons from "./NavigationButtons.svelte";
    import Notices from "./Notices.svelte";
    import { focusShownPage } from "./PageCard.svelte";
    import PageColumns, { type ColumnCard } from "./PageColumns.svelte";
    import { PageZoom } from "./PageZoom";
    import { firstPaintHandler } from "./peek-paint";
    import PeekLayer from "./PeekLayer.svelte";
    import ExtensionReviewLayer from "./prompts/ExtensionReview.svelte";
    import { WindowPrompts } from "./prompts/WindowPrompts.svelte";
    import QuestionSheets from "./questions/QuestionSheets.svelte";
    import { WindowQuestions } from "./questions/WindowQuestions.svelte";
    import { Sidebar } from "./Sidebar";
    import PageAddress from "./Sidebar/PageAddress.svelte";
    import { SidebarMenus } from "./Sidebar/SidebarMenus";
    import { WindowSidebar } from "./Sidebar/WindowSidebar.svelte";
    import SidebarDialogLayer from "./SidebarDialogs.svelte";
    import SidebarSlot from "./SidebarSlot.svelte";
    import { SpaceBanner } from "./SpaceBanner";
    import SpaceCard, { type CardHost } from "./SpaceCard.svelte";
    import TitleBar from "./TitleBar.svelte";
    import { WindowActionPerformer } from "./WindowActionPerformer.svelte";
    import { WindowChromeLayout } from "./WindowChromeLayout.svelte";
    import { WindowCommandContext } from "./WindowCommandContext";
    import { WindowCommands } from "./WindowCommands";
    import { WindowContents } from "./WindowContents.svelte";
    import { WindowFindPages } from "./WindowFindPages.svelte";
    import { WindowPeek } from "./WindowPeek.svelte";
    import { WindowShortcuts } from "./WindowShortcuts.svelte";
    import { WindowSpaceState } from "./WindowSpaceState.svelte";

    /**
     * One Crest window: the Space's banner behind everything, the sidebar over it
     * and the page card beside it. What the window shows is the core's window
     * state; the window opens a page for the tab it shows when none is open.
     */
    let { session, menuLayer }: { session: Session; menuLayer: MenuLayer } = $props();

    const browsing = $derived(new Browsing(session));
    // The parts of the window: what it shows, its sidebar, lists, Settings,
    // Peek, recent-tab switcher and page zoom, which its commands and the
    // platform actions the core asks of it act on.
    const opened = untrack(() => session);
    const downloads = new Downloads(opened);
    const contents = new WindowContents(opened);
    const clipboard = new WindowClipboard(opened.shell);
    const modifiers = new HeldModifiers();
    const windowQuestions = new WindowQuestions(opened);
    const windowSidebar = new WindowSidebar(opened, contents, modifiers, windowQuestions);
    const utilities = new UtilityPresentation(opened);
    const windowSettings = new WindowSettings(opened, contents);
    const windowPeek = new WindowPeek(opened, contents);
    const recentTabs = new RecentTabHold(opened);
    const pageFinds = new WindowFindPages(opened);
    const pageZoom = new PageZoom(opened.core);
    const spaceQuestions = new SpaceQuestions(opened, windowQuestions);
    new WindowPrompts(opened, windowQuestions, downloads);
    const commandContext = new WindowCommandContext(
        opened,
        contents,
        windowPeek,
        windowSidebar,
        utilities,
        pageFinds,
        pageZoom,
    );
    const commands = new WindowCommands(
        opened,
        contents,
        commandContext,
        windowPeek,
        windowSettings,
        recentTabs,
        clipboard,
        modifiers,
    );
    const palette = commands.palette;
    const windowMenus = new CoreMenuPresenter(
        opened,
        commandContext,
        untrack(() => menuLayer),
    );
    const sidebarMenus = new SidebarMenus(opened, windowSidebar, windowMenus);
    new WindowShortcuts(
        opened,
        commands,
        palette,
        windowPeek,
        recentTabs,
        untrack(() => menuLayer),
    );
    new WindowActionPerformer(opened, {
        window: new HostWindow(opened.shell),
        pages: new HostPages(opened, contents, pageFinds),
        zoom: pageZoom,
        sidebar: windowSidebar,
        palette,
        utilities,
        settings: windowSettings,
        setup: SetupLauncher.shared,
        spaces: spaceQuestions,
        peek: windowPeek,
        downloads,
        extensions,
        clipboard,
    });
    const projection = new WindowSpaceState(
        {
            get session() {
                return session;
            },
        },
        opened,
        contents,
        spaceQuestions,
    );

    // Pictures of the pages the window shows, for the recent-tab switcher:
    // taken once a page has shown for a second and a half, and again after it
    // finishes loading or goes somewhere else.
    const pictures = new TabPictures();
    $effect(() => () => {
        pictures.clear();
        pageStills.clear();
    });
    const pictured = $derived(
        projection.shownCards.flatMap((tabId) => {
            const shownPage = projection.pages.find((candidate) => candidate.tabId === tabId);
            return shownPage?.phase.name === "live" && shownPage.live.url && !shownPage.live.isLoading
                ? [{ pageId: shownPage.id, tabId, address: shownPage.live.url }]
                : [];
        }),
    );
    const picturedKey = $derived(pictured.map((entry) => `${entry.pageId} ${entry.address}`).join());
    $effect(() => {
        if (!session.shell || !picturedKey) return;
        const timer = setTimeout(() => {
            for (const entry of pictured) pictures.capture(session.core, entry);
        }, 1500);
        return () => clearTimeout(timer);
    });

    const bindings = $derived(coreState(session).shortcuts?.bindings);

    const layout = new WindowChromeLayout(opened, projection, windowSidebar);
    // What a page's engine reports reaches the page's find bar, and the
    // pop-ups it blocked and the pop-up choice it enforces follow its documents.
    $effect(() => {
        const shell = session.shell;
        if (!shell) return;
        shell.onPresentation = (bytes) => {
            const presentation = readEnginePresentation(new WireReader(bytes));
            pageFinds.presented(presentation);
            if (presentation.$kind === "PageNavigationCommitted") windowPeek.committed(presentation.pageId);
            if (
                presentation.$kind === "ContentMessagePosted" &&
                presentation.handler === firstPaintHandler &&
                presentation.frame.isMainFrame &&
                presentation.body === "true"
            ) {
                windowPeek.painted(presentation.pageId);
            }
            if (presentation.$kind === "PeekRequested") windowPeek.requested(presentation);
            if (presentation.$kind === "PageCaptured") {
                pictures.received(presentation);
                pageStills.received(presentation);
            }
            extensions.presented(session, presentation);
            void blockedPopups.presented(session.core, presentation, session.workspaceId);
        };
        return () => {
            shell.onPresentation = undefined;
        };
    });
    // The engine takes each current document's saved pop-up decision.
    $effect(() => {
        const model = coreState(session);
        untrack(() => {
            if (!session.shell) return;
            const pages = [...model.pages.values()].filter(
                (candidate) => candidate.workspaceId === session.workspaceId && candidate.phase.holdsEnginePage,
            );
            blockedPopups.synchronizePages(session.core, pages, model.sitePermissionRevision);
        });
    });

    const host: CardHost = {
        finds: pageFinds,
        get session() {
            return session;
        },
        opening: projection.opening,
        loading: projection.loading,
        entering: projection.enteringSpace,
        adopting: windowPeek.adopting,
        get entries() {
            return contents.entryCount;
        },
        commands,
        get bindings() {
            return bindings ?? [];
        },
        get obscured() {
            return palette.isOpen;
        },
        get isPrivate() {
            return projection.isPrivate;
        },
        get startPageFocus() {
            return palette.startPageFocus;
        },
        get livePageIds() {
            return projection.livePageIds;
        },
        get spaces() {
            return projection.spaces;
        },
        menus: windowMenus,
        menuLayer: untrack(() => menuLayer),
    };
    // A press or the keyboard in a card makes it the one the chrome speaks
    // for, and so does the pointer arriving on it where the person asks focus
    // to follow it, unless a field of the window's holds the keys or a drag
    // holds the pointer.
    const focusCard = (tabId: string, byPointer: boolean) => {
        const { space, shownTabId, workspace } = projection;
        if (tabId === shownTabId || !space) return;
        if (byPointer) {
            const active = document.activeElement;
            const editing =
                (active instanceof HTMLInputElement || active instanceof HTMLTextAreaElement) &&
                !active.closest(".page-column");
            if (!workspace?.appPreferences.splitFocusFollowsMouse || palette.isOpen || editing) return;
        }
        return session.core.send(ShowTab({ windowId: session.windowId, spaceId: space.id, tabId })).then(() => {
            if (byPointer) requestAnimationFrame(focusShownPage);
        });
    };
    const editCardLocation = async (tabId: string): Promise<void> => {
        await focusCard(tabId, false);
        await tick();
        if (projection.shownTabId === tabId) palette.openLocation(null);
    };
</script>

{#snippet pageBar(
    barSpace: SpaceState,
    barTab: string | null,
    barPage: PageState | null,
    focused: boolean,
    leading: boolean,
)}
    {#if leading && !layout.sidebar.isDocked}
        <ChromeButton
            symbol={layout.appearance.sidebarOnRight ? "sidebar.right" : "sidebar.left"}
            label="Dock Sidebar"
            className="page-bar-dock"
            onClick={() => layout.toggleDock()}
        />
    {/if}
    <NavigationButtons {browsing} page={barPage} />
    <div class="page-address-host address-area">
        <PageAddress
            {session}
            menus={windowMenus}
            {browsing}
            space={barSpace}
            page={barPage}
            {focused}
            tab={projection.tabIn(barSpace, barTab)}
            activate={barTab ? () => void editCardLocation(barTab) : undefined}
        />
    </div>
{/snippet}

{#if !projection.space}
    <div class="window-loading"></div>
{:else}
    <!-- Inside Crest's own window the title bar is the interface's; in a
       development browser the browser's window has one. -->
    {@const space = projection.space}
    {@const shell = session.shell}
    <div
        bind:this={layout.windowRoot}
        class={`browser-window ${shell ? "with-title-bar" : ""} ${session.paints.toneOf(space).readsLight ? "reads-light" : "reads-dark"} sidebar-${layout.sidebar.name}${layout.cornerless ? " cornerless" : ""}`}
        class:paper-selection={layout.appearance.tabs.selectedTabStyle.liesOnPaper}
        class:tint-selected-pins={layout.appearance.tabs.tintsSelectedPins}
        class:dim-unloaded={layout.appearance.tabs.dimsUnloadedTabs}
        class:top-address={layout.topAddress}
        class:sidebar-right={layout.appearance.sidebarOnRight}
        style:--sidebar-hover-pickup={session.appearance.sidebarMotionFactor
            ? `${presentationPickup.pointer}ms`
            : "0ms"}
        style:--window-inset="{layout.windowInset}px"
        style:--sidebar-gap="{layout.pageSeam}px"
        style:--page-seam="{layout.pageSeam}px"
        style:--page-corner="{layout.pageCorner}px"
        style:--chrome-accent={session.appearance.customAccent
            ? css(session.appearance.customAccent)
            : css(space.settings.paint.primary)}
        style:--custom-chrome-accent={session.appearance.customAccent
            ? css(session.appearance.customAccent)
            : undefined}
        style:--selected-tab-fill={session.appearance.customAccent
            ? "color-mix(in srgb, var(--chrome-accent) 18%, var(--surface-selected))"
            : undefined}
        style:--selected-paper-opacity={layout.appearance.tabs.selectedTabOpacity}
        style:--tab-scale={layout.appearance.tabSize}
        style:--tab-content-scale={layout.appearance.tabContentScale}
        style:--pin-spacing="{layout.appearance.pinSpacing}px"
        style:--sidebar-spacing={layout.appearance.sidebarSpacing.factor}
        style:--sidebar-width="{layout.sidebarWidth}px"
        style:--sidebar-motion-factor={session.appearance.sidebarMotionFactor}
    >
        <SpaceBanner spaces={projection.spaces} spaceId={space.id} paints={session.paints} />
        <SidebarSlot
            appearance={session.appearance}
            paints={session.paints}
            presentation={layout.sidebar}
            onPresentation={(next) => layout.showSidebar(next)}
            morph={layout.sidebarMorph}
            width={layout.sidebarWidth}
            onResize={(width) => layout.resizeSidebar(width)}
            onResizeEnded={(width) => layout.commitSidebarWidth(width)}
            spaceId={space.id}
            spaces={projection.spaces}
            {shell}
            edgeHost={layout.edgeHost}
            {menuLayer}
        >
            <Sidebar
                {session}
                {browsing}
                {space}
                spaces={projection.spaces}
                shownTabId={projection.shownTabId}
                shownTabs={projection.shownTabs}
                page={projection.page}
                pagesByTab={projection.pagesByTab}
                previews={{
                    pictures,
                    enabled:
                        !layout.sidebar.isCollapsed &&
                        !palette.isOpen &&
                        !recentTabs.held &&
                        !windowSidebar.dialog &&
                        !windowQuestions.current,
                }}
                addressInSidebar={!layout.topAddress}
                showsNavigation={!shell && !layout.topAddress}
                downloads={shell ? downloads : null}
                {windowSidebar}
                {sidebarMenus}
                utilityPresentation={utilities}
                docked={layout.sidebar.isDocked}
                onToggleDock={() => layout.toggleDock()}
            />
        </SidebarSlot>
        <SpaceContentStrip
            spaces={projection.spaces}
            liveId={space.id}
            appearance={session.appearance}
            paints={session.paints}
            shownPins={projection.shownPins(space.id)}
            embedsPages={!!shell}
            onRest={focusShownPage}
        >
            {#snippet toolbar()}
                {#if layout.topAddress && projection.cards.tabIds.length < 2 && !windowPeek.coversToolbar}
                    <div
                        class="page-address-toolbar"
                        role="group"
                        aria-label="Address bar"
                        inert={projection.shownSpaceLocked}
                    >
                        {@render pageBar(space, projection.shownTabId, projection.page, true, true)}
                    </div>
                {/if}
            {/snippet}
            {#snippet render(candidate: SpaceState, live: boolean)}
                <!-- Another Space's cards are its preview in passing, still, as the Mac's. -->
                {@const rowCards = projection.cardsIn(candidate, live)}
                {#snippet overlay()}
                    {#if live}
                        <div class="page-row-overlay">
                            {#if windowSidebar.dialog}
                                <SidebarDialogLayer
                                    {session}
                                    dialog={windowSidebar.dialog}
                                    onDone={() => windowSidebar.answered()}
                                />
                            {/if}
                            <ArtworkCreditsSheet questions={spaceQuestions} />
                            <QuestionSheets questions={windowQuestions} />
                            <Notices shell={shell ?? session.engine?.shellStandIn ?? null} core={session.core} />
                        </div>
                    {/if}
                {/snippet}
                <!-- A locked Space's card holds its lock screen, and none of its pages, until it's unlocked. -->
                {#if projection.isLocked(candidate)}
                    <SpaceAccessView
                        {session}
                        menus={windowMenus}
                        space={candidate}
                        spaces={projection.spaces}
                        passive={!live}
                    >
                        {@render overlay()}
                    </SpaceAccessView>
                {:else}
                    <PageColumns
                        splitColumns={projection.splitColumns}
                        cards={rowCards}
                        focusedTabId={projection.tabIdIn(candidate, live)}
                        accent={candidate.settings.paint.primary}
                        interactive={live}
                        onFocus={focusCard}
                    >
                        {#snippet renderCard(tabId: string, card: ColumnCard)}
                            {#if layout.topAddress && rowCards.tabIds.length > 1}
                                {@const cardPage = projection.pageFor(tabId)}
                                <div
                                    class="page-address-toolbar split-address-toolbar"
                                    role="group"
                                    aria-label={`Page bar for ${candidate.tabs.find((tab) => tab.id === tabId)?.displayTitle ?? "page"}`}
                                >
                                    {@render pageBar(
                                        candidate,
                                        tabId,
                                        cardPage,
                                        live && card.focused,
                                        tabId === rowCards.tabIds[0],
                                    )}
                                </div>
                            {/if}
                            <SpaceCard
                                {host}
                                space={candidate}
                                {tabId}
                                pages={projection.pages}
                                passive={!live}
                                {card}
                            />
                        {/snippet}
                        {@render overlay()}
                    </PageColumns>
                {/if}
            {/snippet}
            {#each windowPeek.peek ? [windowPeek.peek] : [] as shownPeek (shownPeek.pageId)}
                <PeekLayer
                    {session}
                    menus={windowMenus}
                    peek={shownPeek}
                    spaces={projection.spaces}
                    hidden={!windowPeek.isShown}
                    guestCommitted={windowPeek.hasCommitted(shownPeek.pageId)}
                    painted={windowPeek.hasPainted(shownPeek.pageId)}
                    onClose={() => windowPeek.closeFromPointer()}
                    onEscape={() => windowPeek.closeFromKeyboard()}
                    onOpenIn={(spaceId) => windowPeek.promote(spaceId)}
                    exit={windowPeek}
                />
            {/each}
        </SpaceContentStrip>
        <!-- The sidebar's edge comes after the page area, whose margin moves the
         window: Chromium lays each box's drag area over those before it. -->
        <div bind:this={layout.edgeHost} class="sidebar-edge-host"></div>
        {#if palette.model}
            <CommandPalette model={palette.model} morph={palette.morph} bindings={bindings ?? []} tabs={space.tabs} />
        {/if}
        <DownloadFlights
            downloads={coreState(session).downloads}
            profileId={space.profileId}
            shows={!palette.isOpen && !!shell}
        />
        {#if recentTabs.held}
            {#key recentTabs.held.key}
                <RecentTabSwitcher
                    {session}
                    spaces={projection.spaces}
                    pagesByTab={projection.pagesByTab}
                    {pictures}
                    start={recentTabs.held.start}
                    register={(controls) => recentTabs.register(controls)}
                    onEnd={() => recentTabs.end()}
                />
            {/key}
        {/if}
        <!-- Where the keyboard goes while the recent-tab switcher is held, from the first press on. -->
        <div
            bind:this={recentTabs.keys}
            class="recent-tabs-keys"
            tabindex="-1"
            aria-hidden="true"
            onkeydown={(event) => recentTabs.keyDown(event)}
            onfocusout={() => recentTabs.lostKeys()}
        ></div>
        <ExtensionReviewLayer {session} />
        <!-- The title bar comes last: Chromium lays each box's drag area over
         those before it and doesn't clip them to scrolling, so a page or
         list scrolled up beneath the title bar would otherwise take back
         the stretch that moves the window. -->
        {#if shell}
            <TitleBar {shell}>
                {#if !layout.topAddress}<NavigationButtons {browsing} page={projection.page} />{/if}
            </TitleBar>
        {/if}
    </div>
{/if}
