import { untrack } from "svelte";

import {
    type ApplySelectionMenuAction,
    type ClearSidebarPicks,
    CollapseFolder,
    type FolderState,
    type MoveSidebarFocus,
    SavedAddressChoice,
    type SelectedTabs,
    SelectionMenuAction,
    ShowTab,
    type SidebarKeyActionVisitor,
    type SpaceState,
    type TabState,
    visitSidebarKeyAction,
} from "@crest/contracts";

import { ShortcutKeys } from "../../core/ShortcutKeys";
import { SpecialKey } from "../../core/SpecialKey";
import type { Session } from "../../Session";
import { SpacePager } from "../../spaces/SpacePager";
import { SidebarCommand } from "./SidebarCommand";
import { SidebarItem } from "./SidebarItem";
import { type Landing, type LiftItem, SidebarLift } from "./SidebarLift.svelte";
import { SidebarLiftReach } from "./SidebarLiftReach";
import type { SidebarMenus } from "./SidebarMenus";
import { SidebarRowMotion } from "./SidebarRowMotion.svelte";
import { SidebarSelectionMotion } from "./SidebarSelectionMotion";
import type { WindowSidebar } from "./WindowSidebar.svelte";

/** The mounted sidebar's input, as in the Mac's BrowserTabSelectionMonitor. */
export class SidebarInput implements SidebarKeyActionVisitor<boolean> {
    // #region Variables

    private readonly session: Session;
    private readonly sidebar: WindowSidebar;
    private readonly menus: SidebarMenus;
    private readonly reach: SidebarLiftReach;
    private liftRevision: number | null;

    /** This window's prepared drag and drop. */
    public readonly drag: SidebarLift;

    /** Where the rows stood before a disclosure starts. */
    public readonly motion: SidebarRowMotion;

    /** Pinned tabs a mixed lift left behind, which shake briefly. */
    public shaken: ReadonlySet<string>;

    private get active(): string | null {
        const shown = this.sidebar.shownTabId;
        return shown ? SidebarItem.tab(shown) : null;
    }

    /** What Close closes while the selection has the keyboard and holds more than the shown tab, or null. */
    private get closable(): string[] | null {
        if (!this.hasKeyboard()) return null;
        const selection = this.sidebar.selection;
        const item = this.selectionItemAt(document.activeElement) ?? selection.current.focused;
        const picks = item ? selection.pickedWith(item) : null;
        return picks?.length === 1 && picks[0] === this.active ? null : picks;
    }

    /** Whether the selection stands in front of the tab, so Close closes it first. */
    public get standsInFront(): boolean {
        return this.closable !== null;
    }

    // #endregion

    // #region Constructors

    /**
     * Binds this mounted sidebar's keys and presses to its own window. The
     * Space manager's board (`reach`) lifts its cards' rows with the same
     * drag, and leaves the window's keys and selection to the window's sidebar.
     */
    public constructor(
        session: Session,
        sidebar: WindowSidebar,
        menus: SidebarMenus,
        reach: SidebarLiftReach = SidebarLiftReach.sidebar,
    ) {
        this.session = session;
        this.sidebar = sidebar;
        this.menus = menus;
        this.reach = reach;
        this.liftRevision = null;
        this.shaken = $state.raw<ReadonlySet<string>>(new Set());
        this.drag = new SidebarLift(session, sidebar, this, reach);
        this.motion = new SidebarRowMotion(
            session,
            sidebar,
            this.drag,
            reach.selects ? new SidebarSelectionMotion() : null,
        );
        if (reach.selects) {
            $effect(() => this.listen());
            $effect(() => {
                const lifting = this.drag.current !== null;
                untrack(() => SpacePager.shared.setLocked(lifting));
            });
        }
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
    public press(item: string, event: PointerEvent & { currentTarget: HTMLElement }): void {
        if (event.button !== 0) return;
        if (!this.reach.selects) {
            this.drag.press(SidebarItem.parts(item), event);
            return;
        }
        const selection = this.sidebar.selection;
        if (event.ctrlKey || event.shiftKey) {
            selection.click(item, event.ctrlKey, event.shiftKey, this.active);
            return;
        }
        const expected = selection.revision;
        const settling = selection.isPicking
            ? selection.settled().then(() => {
                  if (!selection.changedSince(expected)) {
                      this.pickAlone(item);
                      this.liftRevision = selection.revision;
                  }
                  return this.liftItem(item);
              })
            : null;
        const lifted = settling ? SidebarItem.parts(item) : this.liftItem(item);
        if (!settling) this.pickAlone(item);
        if (this.drag.press(lifted, event, settling)) this.liftRevision = selection.revision;
    }

    /** Quietly picks a pressed row that the picks do not hold. */
    private pickAlone(item: string): void {
        const { selection } = this.sidebar;
        if (!selection.pickedWith(item)) selection.click(item, false, false, this.active);
    }

    /** The row `item` names as a lift takes it, with the picks it belongs to. */
    private liftItem(item: string): LiftItem {
        const parts = this.sidebar.selection.pickedWith(item)?.map(SidebarItem.parts);
        if (!parts) return SidebarItem.parts(item);
        return {
            ...SidebarItem.parts(item),
            carried: {
                tabIds: parts.filter(({ kind }) => !kind.opensList).map(({ id }) => id),
                folderIds: parts.filter(({ kind }) => kind.opensList).map(({ id }) => id),
            },
        };
    }

    /** Whether the release activates a row, as opposed to selecting or dropping it. */
    public activates(event: MouseEvent | KeyboardEvent): boolean {
        return !event.ctrlKey && !event.shiftKey && this.drag.activates(event);
    }

    /** Shows a tab and quietly selects the corresponding visible unit. */
    public activate(tabId: string): void {
        const { spaceId } = this.sidebar;
        if (!spaceId) return;
        this.pickTab(tabId);
        void this.session.core.send(ShowTab({ windowId: this.session.windowId, spaceId, tabId }));
    }

    /** The Space manager's cards have no picks of their own. The core shows the tab only if it accepts the return. */
    public showSavedAddress(space: SpaceState, tab: TabState | undefined, event: MouseEvent, picks: boolean): boolean {
        if (!this.activates(event) || !tab?.isAwayFromSavedAddress) return false;
        if (picks) this.pickTab(tab.id);
        this.menus.presenter.choose(
            SavedAddressChoice({
                workspaceId: this.session.workspaceId,
                spaceId: space.id,
                profileId: space.profileId,
                tabId: tab.id,
            }),
        );
        return true;
    }

    private pickTab(tabId: string): void {
        this.sidebar.selection.click(SidebarItem.tab(tabId), false, false, this.active);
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

    /** Releases the pins and moves a released anchor or focus to the first remaining tab. */
    public releasePins(pins: readonly string[], remaining: SelectedTabs): void {
        const selection = this.sidebar.selection;
        if (this.liftRevision === null || selection.changedSince(this.liftRevision)) return;
        const member = remaining.members[0];
        selection.letGo(pins.map(SidebarItem.tab), member ? SidebarItem.tab(member.id) : null);
        this.liftRevision = selection.revision;
        this.shaken = new Set(pins);
    }

    /** Carries the picks to the rows the lift placed if the selection stayed current. */
    public landed({ leftSpace, selected, copies }: Landing): void {
        const { selection } = this.sidebar;
        if (this.liftRevision === null || selection.changedSince(this.liftRevision)) return;
        if (leftSpace) {
            selection.clear();
            return;
        }
        selection.selectAll(
            selected.roots.map((row) => [
                row.kind.opensList ? SidebarItem.folder(row.id) : SidebarItem.tab(copies.get(row.id) ?? row.id),
            ]),
        );
    }

    // #endregion

    // #region Actions - Keys

    private listen(): () => void {
        this.sidebar.input = this;
        const keydown = (event: KeyboardEvent): void => {
            if (event.defaultPrevented || event.isComposing) return;
            if (!this.takeKey(event)) return;
            event.preventDefault();
            event.stopPropagation();
        };
        const pointer = (event: PointerEvent): void => {
            if (event.target instanceof Element) {
                // Menu choices and their modal questions act on the current picks.
                if (event.target.closest('[role="menu"], [aria-modal="true"]')) return;
                if (this.sidebar.element?.contains(event.target) && this.sidebar.elements.contains(event.target))
                    return;
            }
            const { current, isPicking } = this.sidebar.selection;
            if (current.items.size || current.engaged || isPicking) this.sidebar.selection.clear();
        };
        const focus = (event: FocusEvent): void => {
            if (event.target instanceof HTMLEmbedElement && this.sidebar.selection.isEngaged)
                this.sidebar.selection.clear();
        };
        const command = (event: Event): void => {
            if (!(event instanceof SidebarCommand) || event.defaultPrevented) return;
            if (this.takeKey(event)) event.preventDefault();
        };
        window.addEventListener("keydown", keydown, true);
        window.addEventListener("pointerdown", pointer, true);
        window.addEventListener(SidebarCommand.eventName, command);
        document.addEventListener("focusin", focus);
        return () => {
            if (this.sidebar.input === this) this.sidebar.input = null;
            window.removeEventListener("keydown", keydown, true);
            window.removeEventListener("pointerdown", pointer, true);
            window.removeEventListener(SidebarCommand.eventName, command);
            document.removeEventListener("focusin", focus);
        };
    }

    private hasKeyboard(): boolean {
        if (this.menus.presenter.showsMenu) return false;
        const active = document.activeElement;
        return active === document.body ? this.sidebar.selection.isEngaged : this.rowHasFocus(active);
    }

    private rowHasFocus(active: Element | null): boolean {
        return (
            active instanceof HTMLElement &&
            !active.isContentEditable &&
            !active.closest("button, input, select, textarea, [data-roving-action]") &&
            !!this.sidebar.element?.contains(active) &&
            this.sidebar.elements.contains(active)
        );
    }

    private takeKey(event: KeyboardEvent | SidebarCommand): boolean {
        // The pointer's Escape listener also runs when focus left the lifted row.
        const command = event instanceof SidebarCommand;
        if (!this.hasKeyboard() && (command || !this.drag.current || !SpecialKey.escape.matches(event))) return false;
        const keys = command ? event.keys : ShortcutKeys.pressed(event);
        if (!keys) return false;
        const binding = this.session.core.state.shortcuts?.sidebar.find(
            (candidate) =>
                candidate.keys.key === keys.key &&
                candidate.keys.isSpecialKey === keys.isSpecialKey &&
                candidate.keys.modifiers === (keys.modifiers & ~candidate.ignored),
        );
        return binding ? visitSidebarKeyAction(binding.action, this) : false;
    }

    public clearSidebarPicks({ cancelsDrag }: ClearSidebarPicks): boolean {
        this.sidebar.selection.clear();
        // Let the pointer finish putting the lifted rows back.
        return !cancelsDrag || !this.drag.current;
    }

    public pickAllSidebarRows(): boolean {
        this.sidebar.selection.selectAll();
        return true;
    }

    public applySelectionMenuAction({ action }: ApplySelectionMenuAction): boolean {
        const { selection } = this.sidebar;
        const row = selection.isPicking ? undefined : this.selectionItemAt(document.activeElement);
        return this.whenSettled(() => {
            const item = row ?? selection.current.focused;
            return item !== null && this.act(selection.pickedWith(item), action);
        });
    }

    public moveSidebarFocus({ step }: MoveSidebarFocus): boolean {
        const { selection } = this.sidebar;
        if (!selection.units.length) return false;
        // The row still has the keyboard until the previous step lands.
        const from = selection.isStepping ? null : (this.selectionItemAt(document.activeElement) ?? null);
        void selection.step(step, from, this.active).then((unit) => {
            if (unit && this.hasKeyboard()) this.sidebar.elements.focus(unit);
        });
        return true;
    }

    public activateSidebarFocus(): boolean {
        // A focused DOM row handles its own activation unless a pending step is moving focus away.
        const { selection } = this.sidebar;
        if (!selection.isPicking && this.rowHasFocus(document.activeElement)) return false;
        return this.whenSettled(() => {
            const { focused } = selection.current;
            if (!focused || selection.position(focused) < 0) return false;
            const { kind, id } = SidebarItem.parts(focused);
            if (kind.opensList) {
                const folder = this.sidebar.space?.folders.find((candidate) => candidate.id === id);
                if (folder) this.toggleFolder(folder);
            } else {
                this.activate(id);
            }
            return true;
        });
    }

    /** The item the focused row represents, when it belongs to the visible selection. */
    private selectionItemAt(row: Element | null): string | undefined {
        const item = this.sidebar.elements.itemAt(row);
        return item !== undefined && this.sidebar.selection.position(item) >= 0 ? item : undefined;
    }

    /** Closes what is selected together, as the selection's own Archive does, while it stands in front. */
    public closeSelection(): void {
        this.whenSettled(() => this.act(this.closable, SelectionMenuAction.archive));
    }

    private act(picks: string[] | null, action: SelectionMenuAction): boolean {
        if (!picks) return false;
        void this.menus.actOnSelection(picks, action);
        return true;
    }

    /** Finish a pending step before acting, unless the picks or keyboard owner changed meanwhile. */
    private whenSettled(perform: () => boolean): boolean {
        const { selection } = this.sidebar;
        if (!selection.isPicking) return perform();
        const expected = selection.revision;
        void selection.settled().then(() => {
            if (!selection.changedSince(expected) && this.hasKeyboard()) perform();
        });
        return true;
    }

    // #endregion
}
