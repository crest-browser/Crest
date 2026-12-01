import { untrack } from "svelte";

import {
    type PageState,
    SharedPinSidebars,
    type SidebarList,
    type SpaceState,
    TabPlacement,
    type TabState,
    type WindowState,
} from "@crest/contracts";

import type { Session } from "../Session";

// #region Types

interface SharedPinProjection {
    readonly ownerId: string;
    readonly sourceList: SidebarList;
    readonly list: SidebarList;
    readonly tabs: readonly TabState[];
}

// #endregion

/**
 * What a window shows now, as the core's window state says: the Space, the
 * tab it shows there, and that tab's live page. The window's commands, its
 * palette, its sidebar and its Peek all speak for what it shows.
 */
export class WindowContents {
    // #region Variables

    private readonly session: Session;

    private readonly workspace = $derived.by(() => this.session.state.workspaces.get(this.session.workspaceId));
    private readonly listedSpaces = $derived(
        (this.workspace?.order ?? [])
            .map((id) => this.workspace?.spaces.get(id))
            .filter((space): space is SpaceState => !!space),
    );
    private sharedPins = $state.raw<ReadonlyMap<string, SharedPinProjection>>(new Map());

    /** The window's Spaces in sidebar order, with the core's shared pin outlines applied. */
    public readonly spaces = $derived(this.listedSpaces.map((space) => this.presentSharedPins(space)));

    /** The window as the core keeps it. */
    public readonly window: WindowState | undefined = $derived.by(() =>
        this.session.state.windows.get(this.session.windowId),
    );

    /** The Space the window shows. */
    public readonly space: SpaceState | undefined = $derived.by(() =>
        this.spaces.find((space) => space.id === this.window?.shownSpaceId),
    );

    /** The tab the window shows in its Space, or null. */
    public readonly tabId: string | null = $derived(
        this.window?.shownTabs.find((shown) => shown.spaceId === this.window?.shownSpaceId)?.tabId ?? null,
    );

    public readonly tab: TabState | undefined = $derived(
        this.space?.tabs.find((candidate) => candidate.id === this.tabId),
    );

    /** The live page of the tab the window shows, or null while it has none. */
    public readonly page: PageState | null = $derived.by(() => this.pageOf(this.tabId));

    private entries = $state(0);

    /**
     * How many times the window has finished entering a Space or keeping a
     * Peek as a tab, after which each card asks again whether it opens its page.
     */
    public get entryCount(): number {
        return this.entries;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
        $effect(() => {
            const spaces = this.workspace?.spaces;
            if (spaces) return untrack(() => this.readSharedPins(spaces));
        });
    }

    // #endregion

    // #region Actions - Spaces

    private presentSharedPins(space: SpaceState): SpaceState {
        const pins = this.sharedPins.get(space.id);
        if (!pins || pins.ownerId !== space.pinOwnerId) return space;
        const owner = this.workspace?.spaces.get(pins.ownerId);
        const sourceList = owner?.sidebar.lists.find((list) => this.isPinnedList(list));
        if (!owner || !sourceList) return space;

        // The core supplies the pinned list independently of the local lists.
        // If the owner's pinned list changed, use that list so a moved pin
        // appears only in its new place, even across several pending turns.
        const samePins = sourceList === pins.sourceList;
        const list = samePins ? pins.list : sourceList;
        const tabs = samePins ? pins.tabs : owner.tabs.filter((tab) => tab.placement === TabPlacement.pinned);
        const local = space.tabs.filter((tab) => tab.placement !== TabPlacement.pinned);
        return {
            ...space,
            tabs: [...tabs, ...local],
            sidebar: {
                lists: space.sidebar.lists.map((localList) => (this.isPinnedList(localList) ? list : localList)),
            },
        };
    }

    private isPinnedList(list: SidebarList): boolean {
        return list.folderId === null && list.section === TabPlacement.pinned;
    }

    private readSharedPins(spaces: ReadonlyMap<string, SpaceState>): (() => void) | undefined {
        const owners = new Map(
            [...spaces.values()].flatMap((space) =>
                space.pinOwnerId && spaces.has(space.pinOwnerId) ? [[space.id, space.pinOwnerId] as const] : [],
            ),
        );
        const retained = [...this.sharedPins].filter(([id, pins]) => owners.get(id) === pins.ownerId);
        if (retained.length !== this.sharedPins.size) this.sharedPins = new Map(retained);
        if (owners.size === 0) return;

        let current = true;
        const { core, workspaceId } = this.session;
        void core.query(SharedPinSidebars({ workspaceId })).then(
            (sidebars) => {
                if (!current || this.workspace?.spaces !== spaces) return;
                this.sharedPins = new Map(
                    sidebars.flatMap((sidebar) => {
                        const ownerId = owners.get(sidebar.id);
                        const owner = ownerId ? spaces.get(ownerId) : undefined;
                        const sourceList = owner?.sidebar.lists.find((list) => this.isPinnedList(list));
                        const list = sidebar.sidebar.lists.find((list) => this.isPinnedList(list));
                        const tabs = sidebar.tabs.filter((tab) => tab.placement === TabPlacement.pinned);
                        return ownerId && sourceList && list ? [[sidebar.id, { ownerId, sourceList, list, tabs }]] : [];
                    }),
                );
            },
            () => {
                if (current && this.workspace?.spaces === spaces) this.sharedPins = new Map();
            },
        );
        return () => {
            current = false;
        };
    }

    // #endregion

    // #region Actions - Entering

    /** The window finished entering a Space, or keeping a Peek as a tab. */
    public entered(): void {
        this.entries += 1;
    }

    // #endregion

    // #region Actions - Pages

    /** The live page tab `tabId` holds in the window's workspace, or null. */
    public pageOf(tabId: string | null): PageState | null {
        if (tabId === null) return null;
        for (const page of this.session.state.pages.values()) {
            if (page.tabId === tabId && page.phase.holdsEnginePage) return page;
        }
        return null;
    }

    // #endregion
}
