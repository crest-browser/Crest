import { type SelectableRow, type SidebarList, SidebarRowKind, type SpaceState, TabPlacement } from "@crest/contracts";

import { SidebarItem } from "./SidebarItem";

// #region Types

/** The visible lists and their corresponding selection units, in presentation order. */
export interface SidebarProjection {
    readonly spaceId: string;
    readonly profileId: string;
    readonly pinned: SidebarList | undefined;
    readonly current: SidebarList | undefined;
    readonly roots: readonly SidebarList[];
    readonly insides: ReadonlyMap<string, SidebarList>;
    readonly folderMembers: ReadonlyMap<string, readonly string[]>;
    readonly folderCounts: ReadonlyMap<string, number>;
    readonly inherited: ReadonlySet<string>;
    readonly expanded: ReadonlySet<string>;
    readonly units: readonly SelectableRow[];
    readonly positions: ReadonlyMap<string, number>;
}

interface FolderRetention {
    readonly isGroup: boolean;
    readonly kept: Set<string>;
}

interface SpaceProjection {
    readonly space: SpaceState;
    readonly residents: ReadonlySet<string>;
    readonly shown: string | null;
    readonly savedExpanded: boolean;
    readonly disclosureRevision: number;
    readonly retention: ReadonlyMap<string, FolderRetention>;
    readonly view: SidebarProjection;
}

// #endregion

/**
 * The lists a window draws and the units its selection steps through, as in the Mac's
 * BrowserSidebarSelection and BrowserCollapsedFolderTabVisibilityState.
 */
export class VisibleSidebar {
    // #region Variables

    private readonly projections: Map<string, SpaceProjection>;
    private readonly overrides: Set<string>;
    private disclosureRevision: number;

    // #endregion

    // #region Constructors

    /** Starts with no retained folder rows in this window. */
    public constructor() {
        this.projections = new Map();
        this.overrides = new Set();
        this.disclosureRevision = $state(0);
    }

    // #endregion

    // #region Actions - Projection

    /** Shows or folds a nested folder inside another folder's retained rows. */
    public setOverride(folderId: string, open: boolean): void {
        if (open) this.overrides.add(folderId);
        else this.overrides.delete(folderId);
        this.disclosureRevision++;
    }

    /** Keeps only the window's current Spaces, including the ones the pager draws beside it. */
    public prune(spaces: readonly SpaceState[]): void {
        for (const id of this.projections.keys()) {
            if (!spaces.some((space) => space.id === id)) this.projections.delete(id);
        }
    }

    /** Projects the core's lists and the window's own residency and disclosure state. */
    public project(
        space: SpaceState,
        shown: string | null,
        residents: ReadonlySet<string>,
        savedExpanded: boolean,
    ): SidebarProjection {
        const stored = this.projections.get(space.id);
        const previous = stored?.space.profileId === space.profileId ? stored : undefined;
        const sameLists = previous?.space.sidebar === space.sidebar;
        const disclosureRevision = this.disclosureRevision;
        // Only a folded folder can change its visible rows as pages come and go.
        const residencyChanged = !!previous?.retention.size && !this.sameResidents(previous.residents, residents);
        if (
            previous &&
            sameLists &&
            previous.space.folders === space.folders &&
            (!previous.retention.size || previous.shown === shown) &&
            previous.savedExpanded === savedExpanded &&
            previous.disclosureRevision === disclosureRevision &&
            !residencyChanged
        ) {
            return previous.view;
        }

        const lists = space.sidebar.lists;
        const insides = new Map(lists.flatMap((list) => (list.folderId ? [[list.folderId, list] as const] : [])));
        const folderMembers = sameLists ? previous.view.folderMembers : this.indexMembers(insides);
        const folderCounts = sameLists
            ? previous.view.folderCounts
            : new Map(Array.from(insides, ([id, list]) => [id, list.tabCount]));
        const retention = new Map<string, FolderRetention>();
        for (const folder of space.folders) {
            if (!folder.isCollapsed) continue;
            const before = previous?.retention.get(folder.id);
            const resets = !before || before.isGroup !== folder.isGroup;
            const kept = new Set(resets ? [] : before.kept);
            const members = folderMembers.get(folder.id) ?? [];
            if (shown && members.includes(shown)) kept.add(shown);
            if (!folder.isGroup && (resets || residencyChanged || !sameLists)) {
                for (const id of members) if (residents.has(id)) kept.add(id);
            }
            if (resets || residencyChanged || previous?.shown !== shown) {
                for (const id of kept) if (id !== shown && !residents.has(id)) kept.delete(id);
            }
            retention.set(folder.id, { isGroup: folder.isGroup, kept });
        }

        const folders = new Set(space.folders.map((folder) => folder.id));
        const visibleInsides = new Map<string, SidebarList>();
        const inherited = new Set<string>();
        const expanded = new Set<string>();
        const units: SelectableRow[] = [];
        const walk = (list: SidebarList, kept: ReadonlySet<string> | null): SidebarList => {
            const rows = list.rows.filter((row) => {
                if (!row.kind.opensList) {
                    if (kept && !row.members.some((id) => kept.has(id))) return false;
                    const items = row.members.map((id) => ({ kind: SidebarRowKind.tab, id }));
                    units.push({ items, section: list.section });
                    return true;
                }
                if (!folders.has(row.id)) return false;
                const members = folderMembers.get(row.id) ?? [];
                if (kept && !members.some((id) => kept.has(id))) return false;
                units.push({ items: [{ kind: SidebarRowKind.folder, id: row.id }], section: list.section });
                if (kept) inherited.add(row.id);
                else this.overrides.delete(row.id);
                const closed = retention.get(row.id);
                const showsAll = !closed && (!kept || this.overrides.has(row.id));
                if (showsAll) expanded.add(row.id);
                const inside = insides.get(row.id);
                if (inside)
                    visibleInsides.set(row.id, walk(inside, showsAll ? null : (kept ?? closed?.kept ?? new Set())));
                return true;
            });
            return { ...list, rows };
        };

        const pinnedSource = lists.find((list) => list.folderId === null && list.section === TabPlacement.pinned);
        const pinned = pinnedSource && walk(pinnedSource, null);
        const roots = lists
            .filter((list) => !list.folderId && !list.section.isGrid && (savedExpanded || !list.section.isCollapsible))
            .map((list) => walk(list, null));
        const current = roots.find((list) => list.section === TabPlacement.current);
        const positions = new Map<string, number>();
        units.forEach((unit, index) => {
            for (const item of unit.items) positions.set(SidebarItem.of(item), index);
        });
        const view = {
            spaceId: space.id,
            profileId: space.profileId,
            pinned,
            current,
            roots,
            insides: visibleInsides,
            folderMembers,
            folderCounts,
            inherited,
            expanded,
            units,
            positions,
        };
        this.projections.set(space.id, { space, shown, residents, savedExpanded, disclosureRevision, retention, view });
        return view;
    }

    private sameResidents(previous: ReadonlySet<string>, residents: ReadonlySet<string>): boolean {
        if (previous === residents) return true;
        if (previous.size !== residents.size) return false;
        for (const id of residents) if (!previous.has(id)) return false;
        return true;
    }

    private indexMembers(insides: ReadonlyMap<string, SidebarList>): ReadonlyMap<string, readonly string[]> {
        const all = new Map<string, readonly string[]>();
        const members = (id: string): readonly string[] => {
            const cached = all.get(id);
            if (cached) return cached;
            all.set(id, []);
            const tabs =
                insides.get(id)?.rows.flatMap((row) => (row.kind.opensList ? members(row.id) : row.members)) ?? [];
            all.set(id, tabs);
            return tabs;
        };
        for (const id of insides.keys()) members(id);
        return all;
    }

    // #endregion
}
