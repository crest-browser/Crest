<script lang="ts" module>
    import { type PageState, type SpaceState, TabPlacement, TabSurface } from "@crest/contracts";

    import type { SpaceCards } from "./shown-cards";

    /** The cards of a window that shows no Space yet. */
    const noCards: SpaceCards = { tabIds: [], groupId: null, shares: [] };

    /**
     * The pinned tab each Space shows in this window, for the Spaces that show
     * one rather than another tab or a Start Page on entry, as the Mac's page
     * area counts them: neighbours in a group that show the same one share a place.
     */
    function shownPins(
        spaces: readonly SpaceState[],
        shownSpaceId: string,
        shownTabs: ReadonlyMap<string, string>,
        pages: readonly PageState[],
    ): Map<string, string> {
        const pins = new Map<string, string>();
        for (const space of spaces) {
            const tabId = shownTabs.get(space.id);
            const tab = tabId ? space.tabs.find((candidate) => candidate.id === tabId) : undefined;
            if (!tabId || tab?.placement !== TabPlacement.pinned) continue;
            const opensStartPage = tab.surface === TabSurface.webPage && !pages.some((page) => page.tabId === tabId);
            if (space.id === shownSpaceId || !opensStartPage) pins.set(space.id, tabId);
        }
        return pins;
    }
</script>

<script lang="ts">
    import { tick, untrack } from "svelte";

    import {
        AppearanceNumber,
        PagePresentation,
        readEnginePresentation,
        ResizeSplitColumns,
        ShowSpace,
        ShowStartPage,
        ShowTab,
        WireReader,
    } from "@crest/contracts";
    import { CoreRejection } from "@crest/core-client";

    import type { Session } from "../boot";
    import { css } from "../branding";
    import { Browsing } from "../browsing";
    import { Downloads } from "../Downloads.svelte";
    import { extensions } from "../extensions";
    import { opensExternal } from "../external-opening";
    import { presentationPickup } from "../motion";
    import { CommandPalette } from "../palette/CommandPalette";
    import { WindowSettings } from "../settings/WindowSettings";
    import { SetupLauncher } from "../setup/SetupLauncher.svelte";
    import ArtworkCreditsSheet from "../spaces/ArtworkCreditsSheet.svelte";
    import { useChromeLook } from "../spaces/look-blend.svelte";
    import { pageStills } from "../spaces/page-stills";
    import { showAdjacentSpace } from "../spaces/show-space";
    import { isLocked, lockWhenCrestInactive } from "../spaces/space-access";
    import { setSpaceStepper, spacePager } from "../spaces/space-pager";
    import SpaceAccessView from "../spaces/SpaceAccessView.svelte";
    import { SpaceContentStrip } from "../spaces/SpaceContentStrip";
    import { SpaceQuestions } from "../spaces/SpaceQuestions.svelte";
    import { RecentTabHold } from "../switcher/RecentTabHold.svelte";
    import RecentTabSwitcher from "../switcher/RecentTabSwitcher.svelte";
    import { TabPictures } from "../switcher/tab-pictures";
    import { coreState, useCoreVersion } from "../use-core";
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
    import { usePagePresentation } from "./page-presentation.svelte";
    import { pageTools } from "./page-tools";
    import { focusShownPage } from "./PageCard.svelte";
    import PageColumns, { type ColumnCard } from "./PageColumns.svelte";
    import { PageZoom } from "./PageZoom";
    import { firstPaintHandler } from "./peek-paint";
    import PeekLayer from "./PeekLayer.svelte";
    import DownloadApproval from "./prompts/DownloadApproval.svelte";
    import ExtensionReviewLayer from "./prompts/ExtensionReview.svelte";
    import { downloadApproval, permissionPrompt } from "./prompts/prompt-text";
    import QuestionSheets from "./questions/QuestionSheets.svelte";
    import { WindowQuestions } from "./questions/WindowQuestions.svelte";
    import { spaceCards } from "./shown-cards";
    import { Sidebar } from "./Sidebar";
    import PageAddress from "./Sidebar/PageAddress.svelte";
    import { SidebarMenus } from "./Sidebar/SidebarMenus";
    import { WindowSidebar } from "./Sidebar/WindowSidebar.svelte";
    import { captureSidebar, initialSidebarIsPresented, initialSidebarWidth } from "./sidebar-layout";
    import SidebarDialogLayer from "./SidebarDialogs.svelte";
    import SidebarSlot, { type SidebarPresentation } from "./SidebarSlot.svelte";
    import { SpaceBanner } from "./SpaceBanner";
    import SpaceCard, { type CardHost } from "./SpaceCard.svelte";
    import TitleBar from "./TitleBar.svelte";
    import { WindowActionPerformer } from "./WindowActionPerformer.svelte";
    import { WindowCommandContext } from "./WindowCommandContext";
    import { WindowCommands } from "./WindowCommands";
    import { WindowContents } from "./WindowContents.svelte";
    import { useWindowIsCornerless } from "./WindowControls.svelte";
    import { WindowPeek } from "./WindowPeek.svelte";
    import { WindowShortcuts } from "./WindowShortcuts.svelte";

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
    const pageZoom = new PageZoom(opened.core);
    const spaceQuestions = new SpaceQuestions(opened, windowQuestions);
    const commandContext = new WindowCommandContext(
        opened,
        contents,
        windowPeek,
        windowSidebar,
        utilities,
        pageTools,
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
        pages: new HostPages(opened, contents),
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
    const window = $derived(coreState(session).windows.get(session.windowId));
    const workspace = $derived(coreState(session).workspaces.get(session.workspaceId));
    const spaces = $derived(
        (workspace?.order ?? []).map((id) => workspace?.spaces.get(id)).filter((space): space is SpaceState => !!space),
    );
    const space = $derived(window ? workspace?.spaces.get(window.shownSpaceId) : undefined);
    const shownSpaceId = $derived(space?.id ?? null);
    const shownTabId = $derived(
        window?.shownTabs.find((shown) => shown.spaceId === window.shownSpaceId)?.tabId ?? null,
    );
    const shownTabs = $derived(
        new Map(
            (window?.shownTabs ?? []).flatMap((shown) => (shown.tabId ? [[shown.spaceId, shown.tabId] as const] : [])),
        ),
    );
    // Links and documents other apps hand Crest open where the core places
    // them, once the window shows the browser rather than first-run Setup.
    $effect(() => untrack(() => opensExternal(session)));

    // The Space pager follows the Space the window shows, and asks for the one a swipe settles on.
    const spaceIds = $derived(spaces.map((candidate) => candidate.id).join());
    $effect(() => {
        const ids = spaceIds;
        const shownId = shownSpaceId;
        if (shownId === null) return;
        untrack(() =>
            spacePager.update(ids.split(","), shownId, (spaceId) => {
                pageStills.leaving(session.core);
                void session.core
                    .send(ShowSpace({ windowId: session.windowId, spaceId }))
                    .catch(() => spacePager.abandon(spaceId));
            }),
        );
    });
    $effect(() =>
        untrack(() =>
            setSpaceStepper(
                (direction) => void showAdjacentSpace(session.core, session.windowId, direction).catch(() => undefined),
            ),
        ),
    );
    // A Space whose deletion the last launch began goes now, as the Mac's window carries it on.
    $effect(() => untrack(() => spaceQuestions.resumeDeletions()));
    // Spaces that ask for authentication lock once Crest is no longer in front, as the Mac's do.
    $effect(() => untrack(() => lockWhenCrestInactive(session)));
    const pages = $derived(
        [...coreState(session).pages.values()].filter((candidate) => candidate.phase.holdsEnginePage),
    );
    const pagesByTab = $derived(
        new Map(pages.flatMap((candidate) => (candidate.tabId ? [[candidate.tabId, candidate.id] as const] : []))),
    );
    const page = $derived(pages.find((candidate) => candidate.tabId === shownTabId) ?? null);
    const opening = new Set<string>();
    const tab = $derived(space?.tabs.find((candidate) => candidate.id === shownTabId));

    // What the page card shows is the core's answer for the shown tab. A tab
    // whose surface is a page and that has none restores itself, as the Mac's
    // window restores the tab it shows.
    const presentation = usePagePresentation(
        untrack(() => session.core),
        () => ({
            surface: tab?.surface ?? null,
            hasPage: page !== null,
            hasNavigationFailure: !!page?.live.failure,
            hasProcessFailure: false,
            restoresUnloaded: true,
        }),
    );
    const showsStartPage = $derived(presentation.current === PagePresentation.startPage);

    // Entering a Space shows the pages it holds, but does not open its
    // remembered unloaded tab on the person's behalf: the window shows a Start
    // Page there instead, as the Mac's does. The tab the session remembers
    // stays as it was.
    let enteredSpace: string | null = null;
    const enteringSpace: { current: string | null } = { current: null };
    // Only entering another Space asks this.
    $effect(() => {
        const entered = shownSpaceId;
        untrack(() => {
            const previous = enteredSpace;
            enteredSpace = entered;
            if (!space || previous === null || previous === space.id) return;
            if (tab?.surface !== TabSurface.webPage || page) return;
            const spaceId = space.id;
            enteringSpace.current = spaceId;
            void session.core
                .send(
                    ShowStartPage({
                        workspaceId: session.workspaceId,
                        windowId: session.windowId,
                        spaceId,
                        tabId: crypto.randomUUID(),
                        outsideSplits: true,
                        placesAsNewTab: false,
                    }),
                )
                .catch((error: unknown) => {
                    if (!(error instanceof CoreRejection)) throw error;
                })
                .finally(() => {
                    if (enteringSpace.current === spaceId) enteringSpace.current = null;
                    contents.entered();
                });
        });
    });

    // Each card the window shows opens its own tab's page (SpaceCard); a page's
    // first load goes through the core's Navigate.
    const loading = new Set<string>();

    // The window's commands act on what it shows now, from the keys the core
    // binds them to on this device, for the commands the window can run now.
    const cards = $derived(space ? spaceCards(window, space.id, shownTabId) : noCards);
    const shownCards = $derived(cards.tabIds);

    // Pictures of the pages the window shows, for the recent-tab switcher:
    // taken once a page has shown for a second and a half, and again after it
    // finishes loading or goes somewhere else.
    const pictures = new TabPictures();
    $effect(() => () => {
        pictures.clear();
        pageStills.clear();
    });
    const pictured = $derived(
        shownCards.flatMap((tabId) => {
            const shownPage = pages.find((candidate) => candidate.tabId === tabId);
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

    // Where the sidebar is: Ctrl+S hides it or docks it again, and its own
    // button floats it over the page or docks it, as on the Mac. The window
    // keeps whether it is shown, and its width, on this device.
    const sidebarMorph = windowSidebar.morph;
    let edgeHost = $state<HTMLDivElement | null>(null);
    let windowRoot = $state<HTMLDivElement | null>(null);
    // The window's chrome takes the look the Space pager stands at, as it moves;
    // and, as the window draws again with each batch, any part of it drawn anew.
    useChromeLook(
        () => windowRoot,
        () => (useCoreVersion(session), spaces),
        opened.paints,
    );
    const restored = untrack(() => ({
        presented: initialSidebarIsPresented(session.windowId),
        width: initialSidebarWidth(session.windowId),
    }));
    let sidebar = $state<SidebarPresentation>(restored.presented ? "docked" : "collapsed");
    let sidebarWidth = $state(restored.width);
    let committedWidth = restored.width;
    const commitSidebarWidth = (width: number): void => {
        if (width === committedWidth) return;
        committedWidth = width;
        captureSidebar(session.windowId, { width });
    };
    let presentedBefore = restored.presented;
    $effect(() => {
        const presented = sidebar === "docked";
        untrack(() => {
            if (presented === presentedBefore) return;
            presentedBefore = presented;
            captureSidebar(session.windowId, { isPresented: presented });
        });
    });
    // What a page's engine reports reaches the page's find bar, and the
    // pop-ups it blocked and the pop-up choice it enforces follow its documents.
    $effect(() => {
        const shell = session.shell;
        if (!shell) return;
        shell.onPresentation = (bytes) => {
            const presentation = readEnginePresentation(new WireReader(bytes));
            if (presentation.$kind === "FindFinished") pageTools.finished(presentation);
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
            blockedPopups.presented(session.core, presentation, (pageId) => {
                const known = session.core.state.pages.get(pageId);
                return known && known.workspaceId === session.workspaceId
                    ? { pageId, spaceId: known.spaceId, url: known.live.url }
                    : null;
            });
        };
        return () => {
            shell.onPresentation = undefined;
        };
    });
    // A change to the Space's choices reaches every page's engine at once, as
    // the Mac's pages take a changed pop-up choice.
    const sitePermissionRevision = $derived(coreState(session).sitePermissionRevision);
    $effect(() => {
        void sitePermissionRevision;
        untrack(() => {
            if (!session.shell) return;
            const pages = [...session.core.state.pages.values()]
                .filter((candidate) => candidate.workspaceId === session.workspaceId && candidate.phase.holdsEnginePage)
                .map((candidate) => ({ pageId: candidate.id, spaceId: candidate.spaceId, url: candidate.live.url }));
            blockedPopups.permissionsChanged(session.core, pages);
        });
    });

    // The page card's corner follows the window's, which a maximized or full-screen window has none of.
    const appearance = $derived(session.appearance.current);
    const cornerless = $derived(useWindowIsCornerless(session.shell));
    const pageSeam = $derived((appearance.windowBorderWidth * 1.5) / AppearanceNumber.windowBorderWidth.standard);
    const pageCorner = $derived(
        appearance.isBorderless ? 0 : Math.max(0, (cornerless ? 13 : 16 - appearance.windowBorderWidth) - pageSeam),
    );
    const shownSpaceLocked = $derived((useCoreVersion(session), !!space && isLocked(session.core, space)));
    const topAddress = $derived(appearance.addressBarPlacement.showsBarInPageCards);

    const isPrivate = $derived(workspace?.kind.isPrivate ?? false);
    const livePageIds = $derived(
        new Set(
            cards.tabIds.flatMap((tabId) => {
                const shownPage = pagesByTab.get(tabId);
                return shownPage ? [shownPage] : [];
            }),
        ),
    );
    const host: CardHost = {
        get session() {
            return session;
        },
        opening,
        loading,
        entering: enteringSpace,
        adopting: windowPeek.adopting,
        get entries() {
            return contents.entryCount;
        },
        commands,
        clipboard,
        get bindings() {
            return bindings ?? [];
        },
        get obscured() {
            return palette.isOpen;
        },
        get isPrivate() {
            return isPrivate;
        },
        get startPageFocus() {
            return palette.startPageFocus;
        },
        get livePageIds() {
            return livePageIds;
        },
        get spaces() {
            return spaces;
        },
        menus: windowMenus,
        menuLayer: untrack(() => menuLayer),
    };
    // A press or the keyboard in a card makes it the one the chrome speaks
    // for, and so does the pointer arriving on it where the person asks focus
    // to follow it, unless a field of the window's holds the keys or a drag
    // holds the pointer.
    const focusCard = (tabId: string, byPointer: boolean) => {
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
        if (shownTabId === tabId) palette.openLocation(null);
    };
</script>

{#snippet pageBar(
    barSpace: SpaceState,
    barTab: string | null,
    barPage: PageState | null,
    focused: boolean,
    leading: boolean,
)}
    {#if leading && sidebar !== "docked"}
        <ChromeButton
            symbol={appearance.sidebarOnRight ? "sidebar.right" : "sidebar.left"}
            label="Dock Sidebar"
            className="page-bar-dock"
            onClick={() => sidebarMorph.current?.toggle()}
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
            tabUrl={barSpace.tabs.find((candidate) => candidate.id === barTab)?.url ?? ""}
            permission={focused ? permissionPrompt(coreState(session), barPage?.id ?? null) : null}
            activate={barTab ? () => void editCardLocation(barTab) : undefined}
        />
    </div>
{/snippet}

{#if !space}
    <div class="window-loading"></div>
{:else}
    <!-- Inside Crest's own window the title bar is the interface's; in a
       development browser the browser's window has one. -->
    {@const shell = session.shell}
    <div
        bind:this={windowRoot}
        class={`browser-window ${shell ? "with-title-bar" : ""} ${session.paints.toneOf(space).readsLight ? "reads-light" : "reads-dark"} sidebar-${sidebar}${cornerless ? " cornerless" : ""}`}
        class:paper-selection={appearance.tabs.selectedTabStyle.liesOnPaper}
        class:tint-selected-pins={appearance.tabs.tintsSelectedPins}
        class:dim-unloaded={appearance.tabs.dimsUnloadedTabs}
        class:top-address={topAddress}
        class:sidebar-right={appearance.sidebarOnRight}
        style:--sidebar-hover-pickup={session.appearance.sidebarMotionFactor
            ? `${presentationPickup.pointer}ms`
            : "0ms"}
        style:--window-inset="{appearance.windowBorderWidth + pageSeam}px"
        style:--sidebar-gap="{pageSeam}px"
        style:--page-seam="{pageSeam}px"
        style:--page-corner="{pageCorner}px"
        style:--chrome-accent={session.appearance.customAccent
            ? css(session.appearance.customAccent)
            : css(space.settings.paint.primary)}
        style:--custom-chrome-accent={session.appearance.customAccent
            ? css(session.appearance.customAccent)
            : undefined}
        style:--selected-tab-fill={session.appearance.customAccent
            ? "color-mix(in srgb, var(--chrome-accent) 18%, var(--surface-selected))"
            : undefined}
        style:--selected-paper-opacity={appearance.tabs.selectedTabOpacity}
        style:--tab-scale={appearance.tabSize}
        style:--tab-content-scale={appearance.tabContentScale}
        style:--pin-spacing="{appearance.pinSpacing}px"
        style:--sidebar-spacing={appearance.sidebarSpacing.factor}
        style:--sidebar-width="{sidebarWidth}px"
        style:--sidebar-motion-factor={session.appearance.sidebarMotionFactor}
    >
        <SpaceBanner {spaces} spaceId={space.id} paints={session.paints} />
        <SidebarSlot
            appearance={session.appearance}
            paints={session.paints}
            presentation={sidebar}
            onPresentation={(next) => (sidebar = next)}
            morph={sidebarMorph}
            width={sidebarWidth}
            onResize={(width) => (sidebarWidth = width)}
            onResizeEnded={commitSidebarWidth}
            spaceId={space.id}
            {spaces}
            {shell}
            {edgeHost}
            {menuLayer}
        >
            <Sidebar
                {session}
                {browsing}
                {space}
                {spaces}
                {shownTabId}
                {shownTabs}
                {page}
                {pagesByTab}
                previews={{
                    pictures,
                    enabled:
                        sidebar !== "collapsed" &&
                        !palette.isOpen &&
                        !recentTabs.held &&
                        !windowSidebar.dialog &&
                        !windowQuestions.current,
                }}
                addressInSidebar={!topAddress}
                showsNavigation={!shell && !topAddress}
                permission={permissionPrompt(coreState(session), page?.id ?? null)}
                downloads={shell ? downloads : null}
                {windowSidebar}
                {sidebarMenus}
                utilityPresentation={utilities}
                docked={sidebar === "docked"}
                onToggleDock={() => sidebarMorph.current?.toggle()}
            />
        </SidebarSlot>
        <SpaceContentStrip
            {spaces}
            liveId={space.id}
            appearance={session.appearance}
            paints={session.paints}
            shownPins={shownPins(spaces, space.id, shownTabs, pages)}
            embedsPages={!!shell}
            onRest={focusShownPage}
        >
            {#snippet toolbar()}
                {#if topAddress && cards.tabIds.length < 2 && !windowPeek.coversToolbar}
                    <div class="page-address-toolbar" role="group" aria-label="Address bar" inert={shownSpaceLocked}>
                        {@render pageBar(space, shownTabId, page, true, true)}
                    </div>
                {/if}
            {/snippet}
            {#snippet render(candidate: SpaceState, live: boolean)}
                <!-- Another Space's cards are its preview in passing, still, as the Mac's. -->
                {@const rowCards = live ? cards : spaceCards(window, candidate.id, shownTabs.get(candidate.id) ?? null)}
                {#snippet overlay()}
                    {#if live}
                        <div class="page-row-overlay">
                            {#if shell}
                                <DownloadApproval
                                    {shell}
                                    {downloads}
                                    asked={downloadApproval(coreState(session))}
                                    spaceName={(spaceId) =>
                                        spaceId ? (workspace?.spaces.get(spaceId)?.settings.name ?? null) : null}
                                />
                            {/if}
                            {#if windowSidebar.dialog}
                                <SidebarDialogLayer
                                    {session}
                                    dialog={windowSidebar.dialog}
                                    onDone={() => windowSidebar.answered()}
                                />
                            {/if}
                            <ArtworkCreditsSheet questions={spaceQuestions} />
                            <QuestionSheets questions={windowQuestions} />
                            <Notices {shell} />
                        </div>
                    {/if}
                {/snippet}
                <!-- A locked Space's card holds its lock screen, and none of its pages, until it's unlocked. -->
                {#if (useCoreVersion(session), isLocked(session.core, candidate))}
                    <SpaceAccessView {session} menus={windowMenus} space={candidate} {spaces} passive={!live}>
                        {@render overlay()}
                    </SpaceAccessView>
                {:else}
                    <PageColumns
                        windowId={session.windowId}
                        cards={rowCards}
                        focusedTabId={live ? shownTabId : (shownTabs.get(candidate.id) ?? null)}
                        accent={candidate.settings.paint.primary}
                        interactive={live}
                        onFocus={focusCard}
                        onResize={(shares) =>
                            rowCards.groupId
                                ? session.core.send(
                                      ResizeSplitColumns({
                                          windowId: session.windowId,
                                          groupId: rowCards.groupId,
                                          shares,
                                      }),
                                  )
                                : Promise.resolve()}
                    >
                        {#snippet renderCard(tabId: string, card: ColumnCard)}
                            {#if topAddress && rowCards.tabIds.length > 1}
                                {@const cardPage = pages.find((candidate) => candidate.tabId === tabId) ?? null}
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
                            <SpaceCard {host} space={candidate} {tabId} {pages} passive={!live} {card} />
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
                    {spaces}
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
        <div bind:this={edgeHost} class="sidebar-edge-host"></div>
        {#if palette.model}
            <CommandPalette
                model={palette.model}
                appearance={session.appearance}
                bindings={bindings ?? []}
                tabs={space.tabs}
            />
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
                    {spaces}
                    {pagesByTab}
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
        <ExtensionReviewLayer {session} {spaces} />
        <!-- The title bar comes last: Chromium lays each box's drag area over
         those before it and doesn't clip them to scrolling, so a page or
         list scrolled up beneath the title bar would otherwise take back
         the stretch that moves the window. -->
        {#if shell}
            <TitleBar {shell}>
                {#if !topAddress}<NavigationButtons {browsing} {page} />{/if}
            </TitleBar>
        {/if}
    </div>
{/if}
