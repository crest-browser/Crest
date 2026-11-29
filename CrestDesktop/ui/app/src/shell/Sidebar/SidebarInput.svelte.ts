import { untrack } from "svelte";

import {
    CollapseFolder,
    type FolderState,
    ReleasePage,
    SelectionMenuAction,
    ShortcutCommand,
    ShowTab,
    TabPlacement,
    type TabState,
} from "@crest/contracts";

import type { Session } from "../../boot";
import type { Browsing } from "../../browsing";
import { spacePager } from "../../spaces/space-pager";
import { droppedJustNow, type LiftItem, useSidebarLift } from "../sidebar-drag.svelte";
import { SidebarCommand, type SidebarKeyStroke } from "./SidebarCommand";
import { SidebarItem } from "./SidebarItem";
import type { SidebarMenus } from "./SidebarMenus";
import { SidebarRowMotion } from "./SidebarRowMotion.svelte";
import type { WindowSidebar } from "./WindowSidebar.svelte";

/** The mounted sidebar's input, as in the Mac's BrowserTabSelectionMonitor. */
export class SidebarInput {
    // #region Static Variables

    private static readonly keys = {
        backspace: 0x08,
        enter: 0x0d,
        escape: 0x1b,
        end: 0x23,
        home: 0x24,
        left: 0x25,
        up: 0x26,
        right: 0x27,
        down: 0x28,
        delete: 0x2e,
        a: 0x41,
        c: 0x43,
        d: 0x44,
    } as const;

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly sidebar: WindowSidebar;
    private readonly menus: SidebarMenus;
    private readonly browsing: Browsing;
    private liftRevision: number | null;

    /** The existing drag binding, which owns lift geometry and the drop. */
    public readonly drag: ReturnType<typeof useSidebarLift>;

    /** Where the rows stood before a disclosure starts. */
    public readonly motion: SidebarRowMotion;

    /** Pinned tabs a mixed lift left behind, which shake briefly. */
    public shaken: ReadonlySet<string>;

    private get active(): string | null {
        const shown = this.sidebar.shownTabId;
        return shown ? SidebarItem.tab(shown) : null;
    }

    // #endregion

    // #region Constructors

    /** Binds this mounted sidebar's keys and presses to its own window. */
    public constructor(session: Session, sidebar: WindowSidebar, menus: SidebarMenus, browsing: Browsing) {
        this.session = session;
        this.sidebar = sidebar;
        this.menus = menus;
        this.browsing = browsing;
        this.liftRevision = null;
        this.shaken = $state.raw<ReadonlySet<string>>(new Set());
        this.drag = useSidebarLift(
            session,
            () => sidebar.spaceId ?? "",
            () => ({
                releasePins: (pins) => this.releasePins(pins),
                landed: ({ leftSpace, selected, copies }) => {
                    if (this.liftRevision === null || sidebar.selection.changedSince(this.liftRevision)) return;
                    if (leftSpace) sidebar.selection.clear();
                    else
                        sidebar.selection.selectAll(
                            selected.roots.map((row) => [
                                row.kind.opensList
                                    ? SidebarItem.folder(row.id)
                                    : SidebarItem.tab(copies.get(row.id) ?? row.id),
                            ]),
                        );
                },
            }),
        );
        this.motion = new SidebarRowMotion(session, sidebar, this.drag);
        $effect(() => this.listen());
        $effect(() => {
            const lifting = this.drag.lift !== null;
            untrack(() => spacePager.setLocked(lifting));
        });
        $effect(() => {
            if (!this.shaken.size) return;
            const timer = setTimeout(() => {
                this.shaken = new Set();
            }, 360);
            return () => clearTimeout(timer);
        });
    }

    // #endregion

    // #region Actions - Pressing

    /** Begins a drag or takes a modifier press on a selectable row. */
    public press(item: string, liftItem: LiftItem, event: PointerEvent & { currentTarget: HTMLElement }): void {
        if (event.button !== 0) return;
        const selection = this.sidebar.selection;
        if (event.ctrlKey || event.shiftKey) {
            selection.click(item, event.ctrlKey, event.shiftKey, this.active);
            return;
        }
        const picks = selection.pickedWith(item);
        if (!picks) selection.click(item, false, false, this.active);
        this.liftRevision = selection.revision;
        const parts = picks?.map(SidebarItem.parts);
        this.drag.press(
            parts
                ? {
                      ...liftItem,
                      carried: {
                          tabIds: parts.filter(({ kind }) => !kind.opensList).map(({ id }) => id),
                          folderIds: parts.filter(({ kind }) => kind.opensList).map(({ id }) => id),
                      },
                  }
                : liftItem,
            event,
        );
    }

    /** Whether the release activates a row, as opposed to selecting or dropping it. */
    public activates(event: MouseEvent | KeyboardEvent): boolean {
        return !event.ctrlKey && !event.shiftKey && !droppedJustNow();
    }

    /** Shows a tab and quietly selects the corresponding visible unit. */
    public activate(tabId: string): void {
        const { spaceId, selection } = this.sidebar;
        if (!spaceId) return;
        selection.click(SidebarItem.tab(tabId), false, false, this.active);
        void this.session.core.send(ShowTab({ windowId: this.session.windowId, spaceId, tabId }));
    }

    /** Opens or closes the folder, including one drawn inside a retained path. */
    public toggleFolder(folder: FolderState): void {
        const { spaceId, projection, visibility } = this.sidebar;
        if (!spaceId || !projection) return;
        this.motion.prepare();
        const opens = !projection.expanded.has(folder.id);
        if (projection.inherited.has(folder.id)) visibility.setOverride(folder.id, opens);
        if (folder.isCollapsed !== opens) return;
        void this.session.core.send(
            CollapseFolder({
                workspaceId: this.session.workspaceId,
                spaceId,
                folderId: folder.id,
                collapsed: !opens,
            }),
        );
    }

    /** Closes a Current tab or releases the page held by a durable tab. */
    public middleClick(tab: TabState, pageId: string | undefined): void {
        if (tab.placement === TabPlacement.current) this.close(tab.id);
        if (tab.placement !== TabPlacement.current && pageId)
            void this.session.core.sendQuietly(ReleasePage({ pageId, keepsState: true }));
    }

    /** Closes the tab in this sidebar's Space. */
    public close(tabId: string): void {
        const spaceId = this.sidebar.spaceId;
        if (spaceId) void this.browsing.closeTab(spaceId, tabId);
    }

    private releasePins(pins: readonly string[]): void {
        const selection = this.sidebar.selection;
        if (this.liftRevision === null || selection.changedSince(this.liftRevision)) return;
        const current = selection.current;
        const release = new Set(pins.map(SidebarItem.tab));
        const items = new Set([...current.items].filter((item) => !release.has(item)));
        const first =
            [...items].flatMap((item) => {
                const { id, kind } = SidebarItem.parts(item);
                return kind.opensList
                    ? (this.sidebar.projection?.folderMembers.get(id) ?? []).map(SidebarItem.tab)
                    : [item];
            })[0] ?? null;
        selection.select({
            ...current,
            items,
            rangeBase: null,
            anchor: current.anchor && release.has(current.anchor) ? first : current.anchor,
            focused: current.focused && release.has(current.focused) ? first : current.focused,
        });
        this.liftRevision = selection.revision;
        this.shaken = new Set(pins);
    }

    // #endregion

    // #region Actions - Keys

    private listen(): () => void {
        const keydown = (event: KeyboardEvent): void => {
            if (
                !this.takeKey({ code: event.keyCode, control: event.ctrlKey, shift: event.shiftKey, alt: event.altKey })
            )
                return;
            event.preventDefault();
            event.stopPropagation();
        };
        const pointer = (event: PointerEvent): void => {
            if (
                event.target instanceof Element &&
                this.sidebar.element?.contains(event.target) &&
                this.sidebar.elements.contains(event.target)
            )
                return;
            const current = this.sidebar.selection.current;
            if (current.items.size || current.engaged) this.sidebar.selection.clear();
        };
        const focus = (event: FocusEvent): void => {
            if (event.target instanceof HTMLEmbedElement && this.sidebar.selection.current.engaged)
                this.sidebar.selection.clear();
        };
        const command = (event: Event): void => {
            if (!(event instanceof SidebarCommand) || event.defaultPrevented) return;
            const taken =
                (event.command === ShortcutCommand.closeTabOrWindow && this.takeClose()) ||
                (event.keys !== null && this.takeKey(event.keys));
            if (taken) event.preventDefault();
        };
        window.addEventListener("keydown", keydown, true);
        window.addEventListener("pointerdown", pointer, true);
        window.addEventListener(SidebarCommand.eventName, command);
        document.addEventListener("focusin", focus);
        return () => {
            window.removeEventListener("keydown", keydown, true);
            window.removeEventListener("pointerdown", pointer, true);
            window.removeEventListener(SidebarCommand.eventName, command);
            document.removeEventListener("focusin", focus);
        };
    }

    private hasKeyboard(): boolean {
        if (!this.sidebar.selection.current.engaged || this.menus.presenter.showsMenu) return false;
        const active = document.activeElement;
        return (
            !(active instanceof HTMLEmbedElement) &&
            !(active instanceof HTMLInputElement) &&
            !(active instanceof HTMLTextAreaElement) &&
            !(active instanceof HTMLElement && active.isContentEditable)
        );
    }

    private takeKey(key: SidebarKeyStroke): boolean {
        if (key.alt) return false;
        const keys = SidebarInput.keys;
        const selection = this.sidebar.selection;
        if (key.code === keys.escape && this.drag.lift) {
            selection.clear();
            return false;
        }
        const active = document.activeElement;
        const onRow =
            active instanceof HTMLElement &&
            !(active instanceof HTMLInputElement) &&
            !active.isContentEditable &&
            !!this.sidebar.element?.contains(active) &&
            this.sidebar.elements.contains(active);
        if (!this.hasKeyboard() && !onRow) return false;
        if (key.code === keys.escape) {
            selection.clear();
            return true;
        }
        if (key.control && key.code === keys.a) {
            if (key.shift) selection.clear();
            else selection.selectAll();
            return true;
        }
        const { focused, anchor } = selection.current;
        if (key.control && !key.shift && focused) {
            const action =
                key.code === keys.c
                    ? SelectionMenuAction.copyLinks
                    : key.code === keys.d
                      ? SelectionMenuAction.duplicate
                      : key.code === keys.backspace || key.code === keys.delete
                        ? SelectionMenuAction.delete
                        : null;
            if (action && this.batch(focused, action)) return true;
        }
        const units = selection.units;
        const moves: readonly number[] = [keys.left, keys.up, keys.right, keys.down, keys.home, keys.end];
        if (moves.includes(key.code) && units.length) {
            const at = Math.max(0, selection.position(focused ?? anchor));
            const backwards = key.code === keys.left || key.code === keys.up || key.code === keys.home;
            const edge = key.control || key.code === keys.home || key.code === keys.end;
            const index = edge
                ? backwards
                    ? 0
                    : units.length - 1
                : Math.min(Math.max(at + (backwards ? -1 : 1), 0), units.length - 1);
            const unit = units[index];
            if (key.shift) selection.click(unit[0], key.control && !edge, true, this.active);
            else selection.selectForKeyboard(unit[0]);
            this.sidebar.elements.focus(unit);
            return true;
        }
        if (onRow || key.code !== keys.enter || !focused) return false;
        const { kind, id } = SidebarItem.parts(focused);
        const folder = this.sidebar.space?.folders.find((candidate) => candidate.id === id);
        if (!kind.opensList) this.activate(id);
        if (kind.opensList && folder) this.toggleFolder(folder);
        return true;
    }

    private takeClose(): boolean {
        const { focused } = this.sidebar.selection.current;
        if (!focused || !this.hasKeyboard()) return false;
        const picks = this.sidebar.selection.pickedWith(focused);
        if (!picks || (picks.length === 1 && picks[0] === this.active)) return false;
        void this.menus.actOnSelection(picks, SelectionMenuAction.archive);
        return true;
    }

    private batch(item: string, action: SelectionMenuAction): boolean {
        const picks = this.sidebar.selection.pickedWith(item);
        if (!picks) return false;
        void this.menus.actOnSelection(picks, action);
        return true;
    }

    // #endregion
}
