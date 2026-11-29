<script lang="ts" module>
    import type { PageState, PermissionAsked, SpaceState } from "@crest/contracts";

    import type { Session } from "../../boot";
    import type { Browsing } from "../../browsing";
    import type { Downloads } from "../../Downloads.svelte";
    import type { UtilityPresentation as WindowUtilities } from "../../utilities/UtilityPresentation.svelte";
    import type { SidebarMenus as WindowSidebarMenus } from "./SidebarMenus";
    import type { PracticeSidebar } from "./WindowSidebar.svelte";
    import type { WindowSidebar } from "./WindowSidebar.svelte";

    interface SidebarProps {
        readonly previews?: { pictures: import("../../switcher/tab-pictures").TabPictures; enabled: boolean };
        readonly session: Session;
        readonly browsing: Browsing;
        readonly space: SpaceState;
        readonly spaces: readonly SpaceState[];
        readonly shownTabId: string | null;
        /** The tab the window shows in each Space, which a Space's page marks as a slide shows it. */
        readonly shownTabs: ReadonlyMap<string, string>;
        readonly page: PageState | null;
        /** Each tab's live page in this window, by tab. */
        readonly pagesByTab: ReadonlyMap<string, string>;
        /** Whether the navigation buttons head the sidebar, as on the Mac, rather than the window's title bar. */
        readonly showsNavigation: boolean;
        readonly addressInSidebar?: boolean;
        /** The shown page's permission request waiting on the person, if any. */
        readonly permission: PermissionAsked | null;
        /** The window's downloads, inside Crest's own window; none in development. */
        readonly downloads: Downloads | null;
        /** The window's sidebar as the rest of the window reaches it, or the practice window's own. */
        readonly windowSidebar: WindowSidebar;
        /** The sidebar's menus, which the core answers, under the window the sidebar stands in. */
        readonly sidebarMenus: WindowSidebarMenus;
        /** The window's utility lists; the practice's sidebar opens none. */
        readonly utilityPresentation?: WindowUtilities;
        /** Whether the sidebar is docked beside the page rather than floating over it. */
        readonly docked: boolean;
        /** Floats a docked sidebar over the page, or docks a floating one. */
        readonly onToggleDock: () => void;
        /** The Getting Started practice this sidebar serves, if it is the practice's rather than the window's. */
        readonly practice?: PracticeSidebar;
    }
</script>

<script lang="ts">
    import { untrack } from "svelte";

    import {
        ChooseTabIcon,
        ExpandSavedTabs,
        type FolderState,
        SetFolderColor,
        SetFolderSymbol,
        type SidebarList,
        TabIconMode,
        TabPlacement,
        type TabState,
    } from "@crest/contracts";

    import { portal } from "../../attachments";
    import { emojiOf } from "../../branding";
    import { residentNativeTabs } from "../../native-tabs";
    import { showSpace } from "../../spaces/show-space";
    import { isLocked } from "../../spaces/space-access";
    import { SpaceIdentityIcon } from "../../spaces/SpaceIdentity";
    import SpacePageStrip from "../../spaces/SpacePageStrip.svelte";
    import SpaceSwitcher from "../../spaces/SpaceSwitcher.svelte";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { coreState, useCoreVersion } from "../../use-core";
    import { CommonListsButton, UtilityFan } from "../../utilities/CommonLists";
    import UtilityList from "../../utilities/UtilityList.svelte";
    import { UtilityPresentation } from "../../utilities/UtilityPresentation.svelte";
    import ChromeButton from "../ChromeButton.svelte";
    import { PinnedExtensionStrip } from "../ExtensionActions";
    import NavigationButtons from "../NavigationButtons.svelte";
    import { ColorPicker, EmojiPicker, Popover } from "../pickers";
    import { previewHandlers, tabPreview } from "../preview-state.svelte";
    import SidebarScrollAffordance from "../SidebarScrollAffordance.svelte";
    import SplitGroupHeader from "../SplitGroupHeader.svelte";
    import TabPreviewLayer from "../TabPreview.svelte";
    import { WindowCommands } from "../WindowCommands";
    import CurrentTabsDivider from "./CurrentTabsDivider.svelte";
    import FolderRow from "./FolderRow.svelte";
    import LiftPreview from "./LiftPreview.svelte";
    import PageAddress from "./PageAddress.svelte";
    import PinnedGrid from "./PinnedGrid.svelte";
    import PinnedTileFace from "./PinnedTileFace.svelte";
    import { SidebarInput } from "./SidebarInput.svelte";
    import { SidebarItem } from "./SidebarItem";
    import TabRow from "./TabRow.svelte";

    /**
     * The window's sidebar: navigation, the address field, the Space's pinned
     * tiles, its organized and open tabs, and the Space switcher. Rows come from
     * the core's sidebar outline, which already orders and nests them.
     */
    let {
        session,
        browsing,
        space,
        spaces,
        shownTabId,
        shownTabs,
        page,
        pagesByTab,
        addressInSidebar = true,
        showsNavigation,
        permission,
        downloads,
        windowSidebar,
        sidebarMenus,
        utilityPresentation,
        docked,
        onToggleDock,
        practice,
        previews,
    }: SidebarProps = $props();

    const owner = untrack(() => windowSidebar);
    const menus = untrack(() => sidebarMenus);
    const aside = $derived(owner.element);
    const input = new SidebarInput(
        untrack(() => session),
        owner,
        menus,
        untrack(() => browsing),
    );
    const lift = $derived(input.drag.lift);

    // The window's utility lists, as the Mac's utility presentation: the list
    // open in place of the Space's tabs, if any, with its search and filter,
    // which the Common Lists button, its fan and Show Downloads open and close.
    // The practice's sidebar opens none of the window's lists.
    const utilities = untrack(() => (practice ? null : (utilityPresentation ?? new UtilityPresentation(session))));
    let windowElement = $state<HTMLElement | null>(null);
    $effect(() => {
        windowElement = aside?.closest<HTMLElement>(".browser-window") ?? null;
    });
    const tabs = $derived(new Map(space.tabs.map((tab) => [tab.id, tab])));
    const folders = $derived(new Map(space.folders.map((folder) => [folder.id, folder])));
    // Native views and practice tabs may hold a resident surface without an engine page.
    const residesWithoutPage = (tabId: string) => (
        useCoreVersion(session),
        !!practice || residentNativeTabs.has(tabId)
    );
    const shownLocked = $derived.by(() => (useCoreVersion(session), isLocked(session.core, space)));
    const residents = $derived.by(() => {
        useCoreVersion(session);
        return new Set([
            ...pagesByTab.keys(),
            ...residentNativeTabs,
            ...(practice ? space.tabs.map((tab) => tab.id) : []),
        ]);
    });
    const projection = $derived(
        owner.visibility.project(space, shownTabId, residents, !!practice || space.settings.isSavedTabsExpanded),
    );
    $effect.pre(() => {
        const id = space.id;
        const visible = projection;
        const selectable = !shownLocked && !utilities?.surface;
        untrack(() => owner.present(id, visible, selectable));
    });
    $effect(() => {
        const visibleSpaces = spaces;
        untrack(() => owner.visibility.prune(visibleSpaces));
    });
    const spaceId = $derived(space.id);
    $effect(() => {
        void spaceId;
        untrack(() => owner.endRename());
    });

    const marked = (item: string) => owner.marked(item, tabs, folders);

    const liftedFolders = $derived.by(() => {
        const carried = lift?.item.carried;
        const found = new Set<string>(carried ? carried.folderIds : lift?.item.kind === "folder" ? [lift.item.id] : []);
        if (found.size > 0) {
            for (let grew = true; grew;) {
                grew = false;
                for (const folder of space.folders) {
                    if (folder.parentId && found.has(folder.parentId) && !found.has(folder.id)) {
                        found.add(folder.id);
                        grew = true;
                    }
                }
            }
        }
        return found;
    });
    const isLifted = (tabId: string) => {
        const carried = lift?.item.carried;
        return carried ? carried.tabIds.includes(tabId) : lift?.item.kind === "tab" && lift.item.id === tabId;
    };
    const gapAt = (section: TabPlacement, folderId: string | null, beforeRow: string | null) =>
        lift?.aim?.kind === "list" &&
        lift.aim.section === section &&
        lift.aim.folderId === folderId &&
        lift.aim.gapBefore === beforeRow;
    const toggleSavedTabs = (pageSpace: SpaceState) => {
        input.motion.prepare();
        void session.core.send(
            ExpandSavedTabs({
                workspaceId: session.workspaceId,
                spaceId: pageSpace.id,
                isExpanded: !pageSpace.settings.isSavedTabsExpanded,
            }),
        );
    };
    const isCurrentTop = (list: SidebarList) => list.folderId === null && list.section === TabPlacement.current;
    const openNewTab = () => (practice ? practice.openExampleTab() : WindowCommands.of(session)?.palette.openNewTab());
    // The card says what the tile is, where the person keeps previews, which each change reads again.
    const tileTitle = (tab: TabState) =>
        session.appearance.current.previewsTabsOnHover ? undefined : tab.displayTitle;

    /**
     * What the shown Space's page draws as the person uses it. A page a slide
     * shows beside it is drawn still: no selection, lift or rename of its own.
     */
    const pageView = (pageSpace: SpaceState, isLive: boolean) => {
        const pageTabs = isLive ? tabs : new Map(pageSpace.tabs.map((tab) => [tab.id, tab]));
        const pageShownTabId = isLive ? shownTabId : (shownTabs.get(pageSpace.id) ?? null);
        const pageLift = isLive ? lift : null;
        const pageIsLifted = isLive ? isLifted : () => false;
        // The practice always shows its saved tabs, as the Mac's does.
        const savedTabsExpanded = !!practice || pageSpace.settings.isSavedTabsExpanded;
        const rows = isLive
            ? projection
            : owner.visibility.project(pageSpace, pageShownTabId, residents, savedTabsExpanded);
        const pinned = rows.pinned?.rows ?? [];
        const cards = coreState(session)
            .windows.get(session.windowId)
            ?.cards.find((candidate) => candidate.spaceId === pageSpace.id);
        const canClearAll = isLive && !shownLocked && (rows.current?.tabCount ?? 0) > 0;
        return {
            tabs: pageTabs,
            folders: isLive ? folders : new Map(pageSpace.folders.map((folder) => [folder.id, folder])),
            shownTabId: pageShownTabId,
            rows,
            live: isLive,
            cards,
            lift: pageLift,
            renamedTab: isLive ? owner.renamedTab : null,
            renamedFolder: isLive ? owner.renamedFolder : null,
            shaken: isLive ? input.shaken : new Set<string>(),
            liftedFolders: isLive ? liftedFolders : new Set<string>(),
            marked: isLive ? marked : () => false,
            isLifted: pageIsLifted,
            gapAt: isLive ? gapAt : () => false,
            savedTabsExpanded,
            pinnedTabs: pinned.flatMap((row) => pageTabs.get(row.id) ?? []),
            pinnedCount: pinned.filter((row) => pageTabs.has(row.id) && !pageIsLifted(row.id)).length,
            showsPins: pinned.length > 0 || !!pageLift,
            rest: rows.roots,
            canClearAll,
            canClearOthers: isLive && !shownLocked && (cards?.canClearOthers ?? canClearAll),
        };
    };

    // The folder or tab whose look is being chosen, while it stands.
    const lookedFolder = $derived(owner.folderLook ? (folders.get(owner.folderLook.folderId) ?? null) : null);
    const lookedTab = $derived(owner.tabLook ? (tabs.get(owner.tabLook.tabId) ?? null) : null);
    const sendLook = (intent: Parameters<typeof session.core.send>[0]) =>
        void session.core.send(intent).catch(() => {});
    const chooseTabLook = (tab: TabState, mode: TabIconMode, emoji: string | null) => {
        void session.core
            .send(
                ChooseTabIcon({
                    workspaceId: session.workspaceId,
                    spaceId: space.id,
                    tabId: tab.id,
                    mode,
                    emoji,
                    accent: null,
                }),
            )
            .catch(() => {});
        owner.closeTabLook();
    };
</script>

<!-- One Space's page of the sidebar, as the Mac's BrowserSidebarSpacePage: its pins, its header and its tabs. -->
{#snippet renderPage(pageSpace: SpaceState, isLive: boolean)}
    {@const view = pageView(pageSpace, isLive)}
    {#snippet newTabRow()}
        <button class="sidebar-row new-tab-row" onclick={openNewTab}>
            <span class="row-glyph"><SymbolIcon name="plus" /></span>
            <span class="row-title">New Tab</span>
        </button>
    {/snippet}
    {#snippet clearLine()}
        <CurrentTabsDivider
            modifiers={owner.modifiers}
            canClearAll={view.canClearAll}
            canClearOthers={view.canClearOthers}
            sidebar={owner}
            spaceId={pageSpace.id}
        />
    {/snippet}
    {#snippet renderList(list: SidebarList)}
        <section
            class={`tab-section${isCurrentTop(list) ? " current-tabs" : ""}${list.folderId && view.liftedFolders.has(list.folderId) ? " lifted" : ""}${view.gapAt(list.section, list.folderId, null) ? " drop-at-end" : ""}`}
            data-list-section={list.section.name}
            data-list-folder={list.folderId ?? ""}
        >
            {#if isCurrentTop(list)}
                {@render clearLine()}
                {@render newTabRow()}
            {/if}
            {#each list.rows as row (row.id)}
                {@const insertsBefore = view.gapAt(list.section, list.folderId, row.id)}
                {#if row.kind.opensList}
                    {@const folder = view.folders.get(row.id)}
                    {#if folder}
                        {@const renamesFolder = view.renamedFolder === folder.id}
                        {@const inside = view.rows.insides.get(folder.id)}
                        <FolderRow
                            {folder}
                            tabCount={view.rows.folderCounts.get(folder.id) ?? 0}
                            expanded={view.rows.expanded.has(folder.id)}
                            elements={owner.elements}
                            depth={row.depth}
                            renaming={renamesFolder}
                            marked={view.marked(SidebarItem.folder(folder.id))}
                            held={view.live && owner.selection.contains(SidebarItem.folder(folder.id))}
                            lifted={view.liftedFolders.has(folder.id)}
                            {insertsBefore}
                            aimedInto={view.lift?.aim?.kind === "folder" && view.lift.aim.folderId === folder.id}
                            onPress={(event) =>
                                !renamesFolder &&
                                input.press(SidebarItem.folder(folder.id), { kind: "folder", id: folder.id }, event)}
                            onToggle={(event) => {
                                if (!input.activates(event)) return;
                                owner.selectFolder(folder.id);
                                input.toggleFolder(folder);
                            }}
                            onContextMenu={(event) => menus.folder(event, space.id, folder.id)}
                            onRenamed={(title) => owner.finishRename(title)}
                        />
                        {#if inside}
                            {@render renderList(inside)}
                        {/if}
                    {/if}
                {:else}
                    {@const members = row.kind.groupsTabs ? row.members : [row.id]}
                    {@const memberTabs = members.map((id) => view.tabs.get(id)).filter((tab): tab is TabState => !!tab)}
                    <!-- A split's group, whose collapsed header keeps only the tab the window shows. -->
                    {@const groupId = row.kind.groupsTabs ? (memberTabs[0]?.splitGroupId ?? null) : null}
                    {@const group = groupId
                        ? (pageSpace.splitGroups.find((candidate) => candidate.id === groupId) ?? null)
                        : null}
                    {@const focusedMember = memberTabs.find((tab) => tab.id === view.shownTabId)?.id ?? null}
                    {@const listed = group?.isCollapsed
                        ? memberTabs.filter((tab) => tab.id === focusedMember)
                        : memberTabs}
                    {#snippet tabRows()}
                        {#each listed as tab (tab.id)}
                            {@const renamesTab = view.renamedTab === tab.id}
                            <!-- A current tab at the top level, in no split, may have a folder made around it; a split's members
                   draw the selection on the split's card. -->
                            <TabRow
                                {session}
                                {tab}
                                pageId={pagesByTab.get(tab.id) ?? null}
                                resident={residesWithoutPage(tab.id)}
                                depth={row.kind.groupsTabs ? row.depth + 1 : row.depth}
                                inSplit={row.kind.groupsTabs}
                                selected={tab.id === view.shownTabId}
                                renaming={renamesTab}
                                row={row.kind.groupsTabs
                                    ? null
                                    : {
                                          id: row.id,
                                          aroundTab: list.section === TabPlacement.current && list.folderId === null,
                                      }}
                                marked={!row.kind.groupsTabs && view.marked(SidebarItem.tab(tab.id))}
                                held={view.live && owner.selection.contains(SidebarItem.tab(tab.id))}
                                lifted={view.isLifted(tab.id)}
                                elements={owner.elements}
                                insertsBefore={insertsBefore && !row.kind.groupsTabs}
                                aimedAround={view.lift?.aim?.kind === "aroundTab" && view.lift.aim.tabId === tab.id}
                                onPress={(event) =>
                                    !renamesTab &&
                                    input.press(SidebarItem.tab(tab.id), { kind: "tab", id: tab.id }, event)}
                                onSelect={(event) => input.activates(event) && input.activate(tab.id)}
                                onClose={() => input.close(tab.id)}
                                onMiddleClick={() => input.middleClick(tab, pagesByTab.get(tab.id))}
                                onContextMenu={(event) => menus.tab(event, space.id, tab.id)}
                                onRenamed={(title) => owner.finishRename(title)}
                            />
                        {/each}
                    {/snippet}
                    {#if row.kind.groupsTabs}
                        {@const splitMarked = row.members.some((id) => view.marked(SidebarItem.tab(id)))}
                        <div
                            class={`split-card${splitMarked ? " unit-selected" : ""}${insertsBefore ? " drop-before" : ""}`}
                            data-row={row.id}
                            data-before-tab={row.members[0]}
                        >
                            {#if groupId}
                                <!-- Where the window's selection holds a member, the menu is the selection's. -->
                                <SplitGroupHeader
                                    {session}
                                    space={pageSpace}
                                    {groupId}
                                    {group}
                                    members={memberTabs}
                                    focusedId={focusedMember}
                                    focusedDeck={view.cards?.splitGroupId === groupId ? view.cards.focusedDeck : null}
                                    {pagesByTab}
                                    depth={row.depth}
                                    sidebar={owner}
                                    {menus}
                                    motion={input.motion}
                                />
                            {/if}
                            {@render tabRows()}
                        </div>
                    {:else}
                        {@render tabRows()}
                    {/if}
                {/if}
            {/each}
        </section>
    {/snippet}
    {#snippet content()}
        {#if !practice}
            <PinnedExtensionStrip
                {session}
                menus={menus.presenter}
                space={pageSpace}
                pageId={page?.id ?? null}
                pageKey={`${page?.live.url ?? ""}|${page?.live.title ?? ""}`}
            />
        {/if}
        {#if view.showsPins}
            <PinnedGrid
                appearance={session.appearance}
                className={`pinned-grid${view.gapAt(TabPlacement.pinned, null, null) ? " drop-at-end" : ""}`}
                count={view.pinnedCount}
                data-list-section={TabPlacement.pinned.name}
                data-list-folder=""
            >
                {#each view.pinnedTabs as tab (tab.id)}
                    {@const pageId = pagesByTab.get(tab.id) ?? null}
                    {@const loaded =
                        residesWithoutPage(tab.id) ||
                        (pageId !== null && coreState(session).pages.get(pageId)?.phase.name === "live")}
                    <!-- The card says what the tile is, where the person keeps previews. -->
                    <!-- svelte-ignore a11y_role_supports_aria_props_implicit -->
                    <button
                        type="button"
                        class={`pinned-tile${tab.id === view.shownTabId ? " selected" : ""}${loaded ? "" : " unloaded"}${view.marked(SidebarItem.tab(tab.id)) ? " unit-selected" : ""}${view.shaken.has(tab.id) ? " shaken" : ""}${view.isLifted(tab.id) ? " lifted" : ""}${view.gapAt(TabPlacement.pinned, null, tab.id) ? " drop-before" : ""}`}
                        data-row={tab.id}
                        data-before-tab={tab.id}
                        {@attach owner.elements.mount(SidebarItem.tab(tab.id))}
                        aria-selected={view.live && owner.selection.contains(SidebarItem.tab(tab.id))}
                        onpointerdown={(event) =>
                            input.press(SidebarItem.tab(tab.id), { kind: "tab", id: tab.id }, event)}
                        onclick={(event) => input.activates(event) && input.activate(tab.id)}
                        onauxclick={(event) => event.button === 1 && input.middleClick(tab, pagesByTab.get(tab.id))}
                        oncontextmenu={(event) => menus.tab(event, space.id, tab.id)}
                        {...previewHandlers(tab.id)}
                        title={tileTitle(tab)}
                    >
                        <PinnedTileFace {session} {tab} {pageId} />
                    </button>
                {/each}
            </PinnedGrid>
        {/if}

        <!-- The practice names its saved tabs under a caption, where the window's sidebar has the Space's header. -->
        {#if practice}
            <p class="practice-saved-caption">Saved</p>
        {:else}
            <div class={`space-header${view.showsPins ? "" : " without-pins"}`}>
                <button
                    class="space-header-title"
                    onclick={() => toggleSavedTabs(pageSpace)}
                    aria-label={`${pageSpace.settings.name} saved tabs`}
                    aria-expanded={view.savedTabsExpanded}
                    {...{ "aria-description": view.savedTabsExpanded ? "Collapses saved tabs" : "Expands saved tabs" }}
                >
                    <!-- The crest and the chevron share one slot, so the title never shifts as the saved tabs open. -->
                    <span
                        class={`space-header-identity${view.savedTabsExpanded ? "" : " collapsed"}`}
                        aria-hidden="true"
                    >
                        <span class="space-header-crest">
                            <SpaceIdentityIcon
                                symbol={pageSpace.settings.symbol}
                                branding={pageSpace.settings.look}
                                paint={pageSpace.settings.paint}
                                size={20}
                            />
                        </span>
                        <span class="space-header-chevron">
                            <SymbolIcon name="chevron.right" size={9} strokeWidth={3} />
                        </span>
                    </span>
                    <span class="space-name">{pageSpace.settings.name}</span>
                    {#if pageSpace.settings.requiresAuthentication}
                        <span class="space-header-lock" aria-label="Private Space">
                            <SymbolIcon name="lock.fill" size={10} strokeWidth={3} />
                        </span>
                    {/if}
                </button>
                <ChromeButton
                    symbol="ellipsis"
                    label="Space Actions"
                    className="space-header-actions"
                    onClick={(button) => menus.spaceActions(button, space.id)}
                />
            </div>
        {/if}

        <!-- The list scrolls under its own affordance: an indicator while it moves, and Show more tabs at rest. -->
        <div class="tab-list-scroll">
            <!-- The empty area offers the Space's own actions, and a double click opens a new tab, as on the Mac. -->
            <!-- svelte-ignore a11y_no_static_element_interactions -->
            <div
                class="tab-list"
                oncontextmenu={(event) => !practice && menus.background(event, space.id)}
                ondblclick={(event) => {
                    if (event.target === event.currentTarget) openNewTab();
                }}
            >
                <!-- The current tabs always stand under the divider, the New Tab row at their top, as on the Mac. -->
                {#each view.rest.filter((list) => list.folderId === null && (list.rows.length > 0 || view.lift || isCurrentTop(list))) as list (`${list.section.name}-${list.folderId ?? "root"}`)}
                    {@render renderList(list)}
                {/each}
                {#if !view.rest.some(isCurrentTop)}
                    <section class="tab-section current-tabs">{@render clearLine()}{@render newTabRow()}</section>
                {/if}
            </div>
            {#if isLive}
                <SidebarScrollAffordance dragging={!!view.lift} />
            {/if}
        </div>
    {/snippet}
    <!-- An open utility list takes the shown Space's page: its pins, its header
       and its tabs. Another Space's page a slide passes shows nothing. -->
    {#if utilities?.surface}
        {#if isLive}
            <UtilityList {session} presentation={utilities} space={pageSpace} {downloads} menus={menus.presenter} />
        {/if}
    {:else if (useCoreVersion(session), isLocked(session.core, pageSpace))}
        <!-- A locked Space's page shows blurred and redacted, and takes nothing, as the Mac's. -->
        <div class="space-page-locked" inert aria-hidden="true" data-testid="space-page-locked">
            {@render content()}
        </div>
    {:else}
        {@render content()}
    {/if}
{/snippet}

<aside bind:this={owner.element} class={`sidebar${practice ? " practice-sidebar" : ""}`}>
    {#if practice}
        <!-- The practice has one Space, and no Space strip to slide. -->
        <div class="space-pages"><div class="space-page">{@render renderPage(space, true)}</div></div>
    {/if}
    {#if !practice && showsNavigation}
        <div class="sidebar-toolbar">
            <span class="window-drag"></span>
            <NavigationButtons {browsing} {page} />
        </div>
    {/if}
    {#if !practice && addressInSidebar && !utilities?.surface}
        <div class="address-area">
            <PageAddress
                {session}
                menus={menus.presenter}
                {browsing}
                {space}
                {page}
                {permission}
                tab={tabs.get(shownTabId ?? "")}
            />
        </div>
    {/if}

    {#if !practice}
        <SpacePageStrip {spaces} liveId={space.id} paints={session.paints} gestureArea={aside} render={renderPage} />
    {/if}

    {#if utilities}
        <SpaceSwitcher
            {spaces}
            selectedId={space.id}
            appearance={session.appearance}
            paints={session.paints}
            onSelect={(spaceId) => void showSpace(session.core, session.windowId, spaceId).catch(() => undefined)}
        >
            {#snippet leading()}
                <ChromeButton
                    symbol={session.appearance.current.sidebarOnRight ? "sidebar.right" : "sidebar.left"}
                    label={docked ? "Hide Sidebar" : "Dock Sidebar"}
                    onClick={onToggleDock}
                />
            {/snippet}
            {#snippet trailing()}
                <CommonListsButton presentation={utilities} menus={menus.presenter} />
            {/snippet}
        </SpaceSwitcher>
    {/if}
    <!-- Over the page beside the sidebar, in the window's colours, whatever moves the sidebar's card. -->
    {#if utilities && windowElement}
        <div style:display="contents" {@attach portal(() => windowElement)}>
            <UtilityFan presentation={utilities} />
        </div>
    {/if}
    {#if owner.folderLook?.choosesColor && lookedFolder}
        <Popover
            anchor={owner.folderLook.anchor}
            label={lookedFolder.isGroup ? "Group Color" : "Folder Color"}
            onClose={() => owner.closeFolderLook()}
        >
            <ColorPicker
                title={lookedFolder.isGroup ? "Group Color" : "Folder Color"}
                color={lookedFolder.displayColor}
                resetTitle={null}
                onChoose={(color) =>
                    sendLook(
                        SetFolderColor({
                            workspaceId: session.workspaceId,
                            spaceId: space.id,
                            folderId: lookedFolder.id,
                            color,
                        }),
                    )}
                onReset={() => owner.closeFolderLook()}
            />
        </Popover>
    {/if}
    {#if owner.folderLook && !owner.folderLook.choosesColor && lookedFolder}
        {@const drawn = lookedFolder.displaySymbol !== "folder" && lookedFolder.displaySymbol !== "folder.fill"}
        <Popover anchor={owner.folderLook.anchor} label="Folder Icon" onClose={() => owner.closeFolderLook()}>
            <EmojiPicker
                title="Folder Icon"
                current={emojiOf(lookedFolder.displaySymbol)}
                resetTitle={drawn ? "Use Folder Icon" : null}
                onChoose={(emoji) => {
                    sendLook(
                        SetFolderSymbol({
                            workspaceId: session.workspaceId,
                            spaceId: space.id,
                            folderId: lookedFolder.id,
                            symbol: `crest.emoji:${emoji}`,
                        }),
                    );
                    owner.closeFolderLook();
                }}
                onReset={() => {
                    sendLook(
                        SetFolderSymbol({
                            workspaceId: session.workspaceId,
                            spaceId: space.id,
                            folderId: lookedFolder.id,
                            symbol: "folder",
                        }),
                    );
                    owner.closeFolderLook();
                }}
            />
        </Popover>
    {/if}
    {#if owner.tabLook && lookedTab}
        <!-- The Mac's BrowserIconCustomizationPresentation for a tab. -->
        <Popover anchor={owner.tabLook.anchor} label="Tab Icon" onClose={() => owner.closeTabLook()}>
            <EmojiPicker
                title="Tab Icon"
                current={emojiOf(lookedTab.symbol)}
                resetTitle={lookedTab.iconMode.followsPage ? null : "Use Website Icon"}
                onChoose={(emoji) => chooseTabLook(lookedTab, TabIconMode.emoji, emoji)}
                onReset={() => chooseTabLook(lookedTab, TabIconMode.automatic, null)}
            />
        </Popover>
    {/if}
    {#if lift}
        <LiftPreview
            {session}
            {lift}
            tab={lift.item.kind === "tab" ? tabs.get(lift.item.id) : undefined}
            folder={lift.item.kind === "folder" ? folders.get(lift.item.id) : undefined}
            pageId={lift.item.kind === "tab" ? (pagesByTab.get(lift.item.id) ?? null) : null}
        />
    {/if}
</aside>

{#if previews}
    <TabPreviewLayer
        {session}
        {space}
        {tabs}
        {shownTabId}
        folderMembers={projection.folderMembers}
        {pagesByTab}
        pictures={previews.pictures}
        enabled={previews.enabled && !shownLocked && !lift && !owner.isRenaming && !utilities?.surface}
        onSelect={(id) => {
            if (!shownLocked) input.activate(id);
        }}
    >
        {#snippet folderRow(tab, inner)}
            <TabRow
                {session}
                {tab}
                preview={inner}
                pageId={pagesByTab.get(tab.id) ?? null}
                resident={residesWithoutPage(tab.id)}
                depth={0}
                inSplit={false}
                selected={tab.id === shownTabId}
                renaming={false}
                row={null}
                marked={false}
                held={false}
                lifted={false}
                insertsBefore={false}
                aimedAround={false}
                onPress={(event) => {
                    if (!owner.elements.row(SidebarItem.tab(tab.id))) {
                        input.press(SidebarItem.tab(tab.id), { kind: "tab", id: tab.id }, event);
                    }
                }}
                onSelect={(event) => {
                    if (!shownLocked && input.activates(event)) {
                        tabPreview.dismiss();
                        input.activate(tab.id);
                    }
                }}
                onClose={() => input.close(tab.id)}
                onMiddleClick={() => input.middleClick(tab, pagesByTab.get(tab.id))}
                onContextMenu={(event) => {
                    tabPreview.dismiss();
                    menus.tab(event, space.id, tab.id);
                }}
                onRenamed={(title) => owner.finishRename(title)}
            />
        {/snippet}
    </TabPreviewLayer>
{/if}
