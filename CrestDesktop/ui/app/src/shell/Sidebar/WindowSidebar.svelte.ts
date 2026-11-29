import {
    type BrandColor,
    NameSplit,
    RenameFolder,
    RenameTab,
    SetSplitIcon,
    TabPlacement,
    type TabState,
    TintSplit,
} from "@crest/contracts";

import type { Session } from "../../boot";
import { FolderDeletion } from "../FolderDeletion";
import type { HeldModifiers } from "../HeldModifiers.svelte";
import { HistoryClearing } from "../HistoryClearing";
import type { WindowQuestions } from "../questions/WindowQuestions.svelte";
import {
    allSelected,
    clicked,
    folderItem,
    inOtherSpace,
    noSelection,
    reconciled,
    type SelectionItem,
    type SelectionUnit,
    tabItem,
    unitsShown,
} from "../sidebar-selection";
import type { WindowContents } from "../WindowContents.svelte";
import { SidebarMultiSelection } from "./SidebarMultiSelection.svelte";

// #region Types

/** A question the sidebar asks over the page, as the Mac's sidebar asks it in a dialog. */
export interface SidebarDialog {
    readonly spaceId: string;
    /** The pinned tab renamed in the dialog, which has no room for a field of its own. */
    readonly tab: TabState;
}

/** The sidebar's motion between docked, floating and hidden, which its slot runs. */
export interface SidebarMotion {
    /** The sidebar's own button: floats a docked sidebar, and docks a floating or hidden one. */
    toggle(): void;
    /** Ctrl+S: hides a docked sidebar, and docks a floating or hidden one. */
    toggleFromShortcut(): void;
}

/** A folder whose icon or colour is being chosen, in a popover beside its row. */
export interface FolderLookChoice {
    readonly folderId: string;
    readonly choosesColor: boolean;
    readonly anchor: DOMRect;
}

/** A tab whose icon is being chosen, in a popover beside its row or tile. */
export interface TabLookChoice {
    readonly tabId: string;
    readonly anchor: DOMRect;
}

/** A split whose icon or colour is being chosen, in a popover beside its header. */
export interface SplitLookChoice {
    readonly groupId: string;
    readonly choosesColor: boolean;
    readonly anchor: DOMRect;
}

// #endregion

/**
 * A window's sidebar as the rest of the window reaches it, as the Mac's
 * sidebar answers its window: showing and hiding it, renaming a tab,
 * folder or split in place, the popovers that choose a folder's, tab's or
 * split's look, the questions it asks over the page, and its selection. Each belongs to the
 * Space the window shows, so a request for another Space is let go.
 */
export class WindowSidebar {
    // #region Variables

    private readonly session: Session;
    private readonly questions: WindowQuestions;
    private readonly contents: WindowContents;

    /** The modifier keys held in the window now, which Clear beside the open tabs reads. */
    public readonly modifiers: HeldModifiers;

    /** The window's selection, which a command's context carries the revision of. */
    public readonly selection = new SidebarMultiSelection();

    /** The sidebar's motion between docked, floating and hidden, once it is on screen. */
    public readonly morph: { current: SidebarMotion | null } = { current: null };

    /** The sidebar's element while it is on screen, whose rows say what can be selected. */
    public element = $state<HTMLElement | null>(null);

    /** The tab being renamed in place, or null. */
    public renamedTab = $state<string | null>(null);

    /** The folder being renamed in place, or null. */
    public renamedFolder = $state<string | null>(null);

    /** The split whose header is being renamed in place, or null. */
    public renamedSplit = $state<string | null>(null);

    /** The folder whose look is being chosen, or null. */
    public folderLook = $state.raw<FolderLookChoice | null>(null);

    /** The tab whose icon is being chosen, or null. */
    public tabLook = $state.raw<TabLookChoice | null>(null);

    /** The split whose icon or colour is being chosen, or null. */
    public splitLook = $state.raw<SplitLookChoice | null>(null);

    /** The question the sidebar asks over the page, or null. */
    public dialog = $state.raw<SidebarDialog | null>(null);

    /** Whether a tab, folder or split is being renamed. */
    public get isRenaming(): boolean {
        return this.renamedTab !== null || this.renamedFolder !== null || this.renamedSplit !== null;
    }

    /** The Space the window shows, whose sidebar this is, or null before it shows one. */
    public get spaceId(): string | null {
        return this.contents.space?.id ?? null;
    }

    // #endregion

    // #region Constructors

    /** The sidebar of the window open over `session`, which asks its questions on that window's `questions`. */
    public constructor(
        session: Session,
        contents: WindowContents,
        modifiers: HeldModifiers,
        questions: WindowQuestions,
    ) {
        this.session = session;
        this.questions = questions;
        this.contents = contents;
        this.modifiers = modifiers;
    }

    // #endregion

    // #region Actions - Presentation

    /** Hides a docked sidebar, or docks a floating or hidden one, as Ctrl+S does. */
    public togglePresentation(): void {
        this.morph.current?.toggleFromShortcut();
    }

    // #endregion

    // #region Actions - Renaming

    /** Starts renaming a tab where it stands; a pinned tile has no room for a field, so it asks in a dialog. */
    public renameTab(spaceId: string, tabId: string): void {
        const tab = this.shows(spaceId)
            ? this.contents.space?.tabs.find((candidate) => candidate.id === tabId)
            : undefined;
        if (!tab) return;
        if (tab.placement === TabPlacement.pinned) {
            this.ask({ spaceId, tab });
            return;
        }
        this.endRename();
        this.renamedTab = tabId;
    }

    /** Starts renaming a folder where it stands. */
    public renameFolder(spaceId: string, folderId: string): void {
        if (!this.shows(spaceId)) return;
        this.endRename();
        this.renamedFolder = folderId;
    }

    /** Starts renaming a split in its header, as the Mac's BrowserSidebarSplitGroupHeader does. */
    public renameSplitGroup(spaceId: string, groupId: string): void {
        if (!this.shows(spaceId)) return;
        this.endRename();
        this.renamedSplit = groupId;
    }

    /** Ends the split's rename, naming it `name`, or its default name when `name` is blank, unless the person let it go. */
    public finishSplitRename(name: string | null): void {
        const space = this.contents.space;
        const groupId = this.renamedSplit;
        this.renamedSplit = null;
        if (!space || groupId === null || name === null) return;
        this.send(
            NameSplit({ workspaceId: this.session.workspaceId, spaceId: space.id, groupId, name: name.trim() || null }),
        );
    }

    /** Ends the rename under way, giving its tab or folder `title` unless the person let it go. */
    public finishRename(title: string | null): void {
        const space = this.contents.space;
        const tabId = this.renamedTab;
        const folderId = this.renamedFolder;
        this.endRename();
        if (!space || title === null) return;
        const { workspaceId } = this.session;
        if (tabId !== null) this.send(RenameTab({ workspaceId, spaceId: space.id, tabId, title }));
        if (folderId !== null) this.send(RenameFolder({ workspaceId, spaceId: space.id, folderId, title }));
    }

    /** Lets a rename go without renaming, as showing another Space does. */
    public endRename(): void {
        this.renamedTab = null;
        this.renamedFolder = null;
        this.renamedSplit = null;
    }

    // #endregion

    // #region Actions - Looks

    /** Opens the popover that chooses a folder's colour, or its icon, beside its row. */
    public chooseFolderLook(spaceId: string, folderId: string, choosesColor: boolean): void {
        const row = this.shows(spaceId) ? this.row(`[data-folder="${folderId}"]`) : undefined;
        if (row) this.folderLook = { folderId, choosesColor, anchor: row.getBoundingClientRect() };
    }

    /** Opens the popover that chooses a tab's icon, beside its row or tile. */
    public chooseTabIcon(spaceId: string, tabId: string): void {
        const selector = `[data-row="${tabId}"], [data-before-tab="${tabId}"], [data-unit~="${tabItem(tabId)}"]`;
        const row = this.shows(spaceId) ? this.row(selector) : undefined;
        if (row) this.tabLook = { tabId, anchor: row.getBoundingClientRect() };
    }

    /** Opens the popover that chooses a split's colour, or its icon, beside its header. */
    public chooseSplitLook(spaceId: string, groupId: string, choosesColor: boolean): void {
        const header = this.shows(spaceId) ? this.row(`[data-split-group="${groupId}"]`) : undefined;
        if (header) this.splitLook = { groupId, choosesColor, anchor: header.getBoundingClientRect() };
    }

    /** Where the popover choosing split `groupId`'s colour stands, while it shows. */
    public splitColorAnchor(groupId: string): DOMRect | null {
        const look = this.splitLook;
        return look?.groupId === groupId && look.choosesColor ? look.anchor : null;
    }

    /** Where the popover choosing split `groupId`'s icon stands, while it shows. */
    public splitIconAnchor(groupId: string): DOMRect | null {
        const look = this.splitLook;
        return look?.groupId === groupId && !look.choosesColor ? look.anchor : null;
    }

    /** Gives the split `tint`, or its default colour for null. */
    public tintSplit(groupId: string, tint: BrandColor | null): void {
        const spaceId = this.spaceId;
        if (spaceId) this.send(TintSplit({ workspaceId: this.session.workspaceId, spaceId, groupId, tint }));
    }

    /** Gives the split `emoji` for its icon, or its members' stacked icons for null, and closes the popover. */
    public setSplitIcon(groupId: string, emoji: string | null): void {
        const spaceId = this.spaceId;
        if (spaceId) this.send(SetSplitIcon({ workspaceId: this.session.workspaceId, spaceId, groupId, emoji }));
        this.closeSplitLook();
    }

    public closeFolderLook(): void {
        this.folderLook = null;
    }

    public closeTabLook(): void {
        this.tabLook = null;
    }

    public closeSplitLook(): void {
        this.splitLook = null;
    }

    /** The shown Space's row `selector` finds, never one of a neighbouring Space a slide keeps drawn. */
    private row(selector: string): HTMLElement | undefined {
        return [...(this.element ?? document).querySelectorAll<HTMLElement>(selector)].find(
            (element) => !inOtherSpace(element),
        );
    }

    // #endregion

    // #region Actions - Questions

    /** Asks `dialog` over the page. */
    public ask(dialog: SidebarDialog): void {
        this.dialog = dialog;
    }

    /** The question the sidebar asked has its answer. */
    public answered(): void {
        this.dialog = null;
    }

    /** Asks the person, on the window's question sheet, to confirm deleting a folder and what it holds. */
    public confirmDeleteFolder(spaceId: string, folderId: string): void {
        const folder = this.shows(spaceId)
            ? this.contents.space?.folders.find((candidate) => candidate.id === folderId)
            : undefined;
        if (folder) void FolderDeletion.ask(this.session, this.questions, spaceId, folder);
    }

    /** Asks the person, on the window's question sheet, to confirm clearing a Space's history. */
    public confirmClearHistory(spaceId: string): void {
        const question = HistoryClearing.about(this.session, spaceId);
        if (question) this.questions.ask(question);
    }

    // #endregion

    // #region Actions - Selection

    /** Selects every row the sidebar shows. */
    public selectAll(spaceId: string): void {
        if (this.shows(spaceId)) this.selection.select(allSelected(this.units()));
    }

    /** Lets the selection go, unless it changed since revision `expected`. */
    public clearSelection(spaceId: string, expected: number | null): void {
        if (this.shows(spaceId)) this.selection.clear(expected);
    }

    /** Adds a tab's row to the selection, as Ctrl-click does. */
    public addTabToSelection(spaceId: string, tabId: string): void {
        if (this.shows(spaceId)) this.add(tabItem(tabId));
    }

    /** Adds a folder's row to the selection, as Ctrl-click does. */
    public addFolderToSelection(spaceId: string, folderId: string): void {
        if (this.shows(spaceId)) this.add(folderItem(folderId));
    }

    /** Selects what an action left selected, unless the selection changed since revision `expected`. */
    public reselect(
        spaceId: string,
        tabIds: readonly string[],
        folderIds: readonly string[],
        expected: number | null,
    ): void {
        if (!this.shows(spaceId) || this.selection.changedSince(expected)) return;
        const units: SelectionUnit[] = [
            ...folderIds.map((id) => [folderItem(id)]),
            ...tabIds.map((id) => [tabItem(id)]),
        ];
        this.selection.select(units.length > 0 ? allSelected(units) : noSelection);
    }

    private add(item: SelectionItem): void {
        const units = this.units();
        const active = this.contents.tabId ? tabItem(this.contents.tabId) : null;
        const current = reconciled(this.selection.current, units);
        this.selection.select(clicked(current, item, units, { command: true, shift: false }, active));
    }

    private units(): SelectionUnit[] {
        return unitsShown(this.element);
    }

    // #endregion

    // #region Actions - Space

    private shows(spaceId: string): boolean {
        return this.contents.space?.id === spaceId;
    }

    private send(intent: Parameters<Session["core"]["send"]>[0]): void {
        // A refusal changes nothing: the tab or folder went meanwhile.
        void this.session.core.send(intent).catch(() => undefined);
    }

    // #endregion
}
