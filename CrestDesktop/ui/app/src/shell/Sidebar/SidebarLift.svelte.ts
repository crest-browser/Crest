import { tick, untrack } from "svelte";

import {
    type DropTargetList,
    messageOfRejection,
    PlaceSidebarLift,
    type PreparedSidebarLift,
    PrepareSidebarLift,
    type Rejection,
    type SelectedTabs,
    type SidebarOutline,
    type SidebarRowKind,
    type SpaceState,
    TabPlacement,
    ToastNotice,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../../boot";
import { failureNotice, notices } from "../../notices";
import { isLocked } from "../../spaces/space-access";
import { useCoreVersion } from "../../use-core";
import { PointerHold } from "../PointerHold";
import { SplitDropZone } from "../SplitDropZone";
import { SidebarElements } from "./SidebarElements";
import type { SidebarLiftAim } from "./SidebarLiftAim";
import { SidebarLiftGeometry, type SidebarLiftScope } from "./SidebarLiftGeometry";
import type { WindowSidebar } from "./WindowSidebar.svelte";

// #region Types

/** The pressed row and, for a selected row, the ordered roots it carries. */
export interface LiftItem {
    readonly kind: SidebarRowKind;
    readonly id: string;
    readonly carried?: { readonly tabIds: readonly string[]; readonly folderIds: readonly string[] };
}

/** What a lifted selection did where it landed. */
export interface Landing {
    readonly leftSpace: boolean;
    readonly selected: SelectedTabs;
    readonly copies: ReadonlyMap<string, string>;
}

/** How the sidebar's input updates its selection when a lift prepares or lands. */
export interface LiftSelection {
    /** Releases the pinned picks the core left behind. */
    releasePins(tabIds: readonly string[], remaining: SelectedTabs): void;
    /** Carries the selection to its new rows if its revision still matches. */
    landed(landing: Landing): void;
}

/** The lifted row, pointer and provisional destination drawn by the sidebar. */
export interface Lift {
    readonly item: LiftItem;
    readonly width: number;
    readonly height: number;
    readonly grab: { readonly x: number; readonly y: number };
    readonly room: number;
    readonly pointer: { readonly x: number; readonly y: number };
    readonly aim: SidebarLiftAim | null;
    readonly refusal: string | null;
}

type RowPositions = ReturnType<typeof SidebarLiftGeometry.layoutOf>;

interface LiftSource {
    readonly placement: TabPlacement;
    readonly folderId: string | null;
    readonly splitId: string | null;
}

interface LiftPress {
    readonly spaceId: string;
    readonly item: LiftItem;
    readonly source: LiftSource;
    readonly outline: SidebarOutline;
    readonly shownTabId: string | null;
}

// #endregion

/** A sidebar's lift, from one prepared selection to one typed drop. */
export class SidebarLift {
    // #region Static Variables

    private static readonly distance = 4;
    private static readonly activationQuiet = 250;
    private static readonly scrollBand = 56;
    private static readonly scrollStep = 14;

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly sidebar: WindowSidebar;
    private readonly selection: LiftSelection;
    private current: Lift | null;
    private plan: PreparedSidebarLift | null;
    private gesture: number;
    private released: boolean;
    private placing: boolean;
    private cleanup: (() => void) | null;
    private pressScope: LiftPress | null;
    private observedOutline: SidebarOutline | undefined;
    private observedTabId: string | null;
    private scope: SidebarLiftScope;
    private roomy: HTMLElement[];
    private quietUntil: number;

    /** The lift as the sidebar and page row draw it. */
    public lift: Lift | null;

    /** Whether releasing a drag should suppress activation of the pressed row. */
    public get suppressesActivation(): boolean {
        return performance.now() < this.quietUntil;
    }

    private get shownPage(): Element | null {
        const { sidebar } = this.scope;
        return sidebar?.querySelector(".space-page:not([aria-hidden])") ?? sidebar;
    }

    // #endregion

    // #region Constructors

    /** Binds the lift to one mounted sidebar and its selection. */
    public constructor(session: Session, sidebar: WindowSidebar, selection: LiftSelection) {
        this.session = session;
        this.sidebar = sidebar;
        this.selection = selection;
        this.current = null;
        this.plan = null;
        this.gesture = 0;
        this.released = false;
        this.placing = false;
        this.cleanup = null;
        this.pressScope = null;
        this.observedOutline = undefined;
        this.observedTabId = null;
        this.scope = { sidebar: null, practice: null };
        this.roomy = [];
        this.quietUntil = 0;
        this.lift = $state.raw<Lift | null>(null);

        $effect(() => {
            const next = this.lift;
            if (next) untrack(() => this.makeRoom(next));
        });
        $effect(() => {
            useCoreVersion(session);
            const outline = sidebar.space?.sidebar;
            const shownTabId = sidebar.shownTabId;
            untrack(() => this.reconcile(outline, shownTabId));
        });
        $effect(() => () => this.end());
    }

    // #endregion

    // #region Actions - Pressing

    /** Prepares the pressed row's capture and reports whether it took the press. */
    public press(item: LiftItem, event: PointerEvent & { currentTarget: HTMLElement }): boolean {
        const space = this.sidebar.space;
        if (event.button !== 0 || this.pressScope || !space) return false;
        const source = this.sourceOf(space, item);
        if (!source) return false;
        const spaceId = space.id;
        const { currentTarget: element, pointerId } = event;
        const start = { x: event.clientX, y: event.clientY };
        const own = ++this.gesture;
        this.pressScope = { spaceId, item, source, outline: space.sidebar, shownTabId: this.sidebar.shownTabId };
        this.scope = {
            sidebar: element.closest<HTMLElement>(".sidebar"),
            practice: element.closest<HTMLElement>("[data-practice-window]"),
        };
        let letGo: (() => void) | null = null;
        let scrolling = 0;

        const scroll = (): void => {
            const now = this.current;
            const list = [...(this.scope.sidebar?.querySelectorAll<HTMLElement>(".tab-list") ?? [])].find(
                (candidate) => !SidebarElements.inOtherSpace(candidate),
            );
            if (!now || !list || this.released) return;
            const bounds = list.getBoundingClientRect();
            const top = SidebarLift.scrollBand - (now.pointer.y - bounds.top);
            const bottom = SidebarLift.scrollBand - (bounds.bottom - now.pointer.y);
            const depth = Math.max(top, bottom) / SidebarLift.scrollBand;
            const inside =
                now.pointer.x >= bounds.left &&
                now.pointer.x <= bounds.right &&
                now.pointer.y >= bounds.top &&
                now.pointer.y <= bounds.bottom;
            if (depth > 0 && inside) {
                list.scrollTop += (top > bottom ? -1 : 1) * SidebarLift.scrollStep * Math.min(depth, 1);
                this.aimAt(now.pointer.x, now.pointer.y);
            }
            scrolling = requestAnimationFrame(scroll);
        };
        const move = (moved: PointerEvent): void => {
            if (moved.pointerId !== pointerId || this.released) return;
            const { clientX: x, clientY: y } = moved;
            if (this.current) {
                this.aimAt(x, y);
                return;
            }
            if (Math.hypot(x - start.x, y - start.y) < SidebarLift.distance) return;
            if (!this.sourceIsPresent()) {
                this.end();
                return;
            }

            const before = SidebarLiftGeometry.drawnOf(this.shownPage);
            const bounds = element.getBoundingClientRect();
            letGo = PointerHold.shared.take();
            element.setPointerCapture(pointerId);
            this.update({
                item,
                width: bounds.width,
                height: bounds.height,
                grab: { x: start.x - bounds.left, y: start.y - bounds.top },
                room: SidebarLiftGeometry.roomFor(item, this.shownPage, bounds.height, this.session.appearance),
                pointer: { x, y },
                aim: null,
                refusal: null,
            });
            this.applyPlan();
            this.aimAt(x, y);
            void tick().then(() => {
                if (this.gesture === own) this.easeFrom(before, this.current);
            });
            scrolling = requestAnimationFrame(scroll);
        };
        const release = (released: PointerEvent): void => {
            if (released.pointerId !== pointerId || this.released) return;
            const now = this.current;
            if (!now) {
                this.end();
                return;
            }
            if (now.pointer.x !== released.clientX || now.pointer.y !== released.clientY)
                this.aimAt(released.clientX, released.clientY);
            this.released = true;
            this.quietUntil = performance.now() + SidebarLift.activationQuiet;
            cancelAnimationFrame(scrolling);
            letGo?.();
            letGo = null;
            if (this.plan) void this.drop();
        };
        const cancel = (): void => {
            void this.putBack();
        };
        const pointerCancel = (cancelled: PointerEvent): void => {
            if (cancelled.pointerId === pointerId && !this.released) cancel();
        };
        const key = (pressed: KeyboardEvent): void => {
            if (pressed.keyCode !== 0x1b || !this.current) return;
            pressed.preventDefault();
            cancel();
        };
        this.cleanup = () => {
            letGo?.();
            cancelAnimationFrame(scrolling);
            window.removeEventListener("pointermove", move);
            window.removeEventListener("pointerup", release);
            window.removeEventListener("pointercancel", pointerCancel);
            window.removeEventListener("keydown", key, true);
            window.removeEventListener("contextmenu", cancel, true);
        };
        window.addEventListener("pointermove", move);
        window.addEventListener("pointerup", release);
        window.addEventListener("pointercancel", pointerCancel);
        window.addEventListener("keydown", key, true);
        window.addEventListener("contextmenu", cancel, true);
        void this.prepare(own, spaceId, item);
        return true;
    }

    private async prepare(own: number, spaceId: string, item: LiftItem): Promise<void> {
        const { core, workspaceId, windowId } = this.session;
        try {
            this.planFor(
                own,
                await core.query(
                    PrepareSidebarLift({
                        workspaceId,
                        windowId,
                        spaceId,
                        pressedRowId: item.id,
                        tabIds: item.carried?.tabIds ?? (item.kind.opensList ? [] : [item.id]),
                        folderIds: item.carried?.folderIds ?? (item.kind.opensList ? [item.id] : []),
                    }),
                ),
            );
        } catch (error) {
            if (!(error instanceof CoreRejection)) throw error;
            if (this.gesture !== own) return;
            if (this.current) this.tell(error.rejection);
            await this.putBack();
        }
    }

    private planFor(own: number, plan: PreparedSidebarLift): void {
        if (this.gesture !== own) return;
        this.plan = plan;
        const now = this.current;
        if (!now) return;
        this.applyPlan();
        // Release freezes the typed anchor, even if a subsequent turn changed the list under it.
        if (this.released) {
            void this.drop();
            return;
        }
        this.aimAt(now.pointer.x, now.pointer.y);
    }

    private applyPlan(): void {
        const { plan, current } = this;
        if (!plan || !current || !plan.releasedPinIds.length) return;
        this.selection.releasePins(plan.releasedPinIds, plan.picks);
        const carried = current.item.carried;
        if (!carried) return;
        this.update({
            ...current,
            item: {
                ...current.item,
                carried: {
                    tabIds: carried.tabIds.filter((id) => !plan.releasedPinIds.includes(id)),
                    folderIds: carried.folderIds,
                },
            },
        });
    }

    private sourceIsPresent(): boolean {
        const { pressScope } = this;
        const { space } = this.sidebar;
        if (!pressScope || !space || space.id !== pressScope.spaceId || isLocked(this.session.core, space))
            return false;
        const before = pressScope.source;
        const now = this.sourceOf(space, pressScope.item);
        return (
            !!now &&
            now.placement === before.placement &&
            now.folderId === before.folderId &&
            now.splitId === before.splitId
        );
    }

    private sourceOf(space: SpaceState, item: LiftItem): LiftSource | null {
        if (item.kind.opensList) {
            const folder = space.folders.find((row) => row.id === item.id);
            return folder ? { placement: folder.location, folderId: folder.parentId, splitId: null } : null;
        }
        const tab = space.tabs.find((row) => row.id === item.id);
        return tab ? { placement: tab.placement, folderId: tab.folderId, splitId: tab.splitGroupId } : null;
    }

    private reconcile(outline: SidebarOutline | undefined, shownTabId: string | null): void {
        const changed = outline !== this.observedOutline || shownTabId !== this.observedTabId;
        this.observedOutline = outline;
        this.observedTabId = shownTabId;
        if (!this.pressScope || this.placing) return;
        if (!this.sourceIsPresent()) {
            void this.putBack();
            return;
        }
        const now = this.current;
        if (changed && now && !this.released) this.aimAt(now.pointer.x, now.pointer.y);
    }

    private currentTargets(): DropTargetList | null {
        const press = this.pressScope;
        return press && press.outline === this.sidebar.space?.sidebar && press.shownTabId === this.sidebar.shownTabId
            ? (this.plan?.targets ?? null)
            : null;
    }

    // #endregion

    // #region Actions - Dropping

    private aimAt(x: number, y: number): void {
        const now = this.current;
        if (!now) return;
        const targets = this.currentTargets();
        const aim = SidebarLiftGeometry.aimUnder(x, y, now.item, targets, this.sidebar.shownTabId, this.scope);
        const refusal = this.plan?.targets.refusal ?? (aim?.split ? targets?.split?.refusal : null);
        this.update({ ...now, pointer: { x, y }, aim, refusal: refusal ? this.message(refusal) : null });
    }

    private async drop(): Promise<void> {
        const { current, plan, pressScope, gesture } = this;
        if (!current || !plan || !pressScope) return;
        const { aim } = current;
        const refusal = plan.targets.refusal ?? (aim?.split ? this.currentTargets()?.split?.refusal : null);
        if (refusal) this.tell(refusal);
        if (!aim || refusal || !this.sourceIsPresent()) return this.putBack();

        this.cleanup?.();
        this.cleanup = null;
        this.placing = true;
        const { core, workspaceId, windowId } = this.session;
        try {
            const changes = await core.send(
                PlaceSidebarLift({
                    workspaceId,
                    windowId,
                    spaceId: pressScope.spaceId,
                    selection: plan.picks.selection,
                    destination: aim.destination,
                }),
            );
            if (this.gesture !== gesture) return;
            if (current.item.carried) {
                const copies = new Map<string, string>();
                for (const change of changes) {
                    if ("copyTabId" in change && change.workspaceId === workspaceId)
                        copies.set(change.sourceTabId, change.copyTabId);
                }
                this.selection.landed({ leftSpace: aim.spaceId !== null, selected: plan.picks, copies });
            }
            await tick();
            if (this.gesture === gesture) this.end();
        } catch (error) {
            if (!(error instanceof CoreRejection)) throw error;
            if (this.gesture !== gesture) return;
            this.tell(error.rejection);
            await this.putBack();
        }
    }

    private message(rejection: Rejection): string {
        return messageOfRejection(rejection) ?? ToastNotice.unavailable.text;
    }

    private tell(rejection: Rejection): void {
        notices.post(failureNotice(this.message(rejection)));
    }

    private update(next: Lift | null): void {
        this.current = next;
        this.lift = next;
        SplitDropZone.shared.set(next?.refusal ? null : (next?.aim?.split?.index ?? null), this.session.windowId);
    }

    private reset(): void {
        this.cleanup?.();
        this.cleanup = null;
        this.gesture++;
        this.released = false;
        this.placing = false;
        this.plan = null;
        this.pressScope = null;
    }

    private end(): void {
        this.reset();
        this.makeRoom(null, true);
        this.update(null);
    }

    private async putBack(): Promise<void> {
        if (!this.current) {
            this.end();
            return;
        }
        const before = SidebarLiftGeometry.drawnOf(this.shownPage);
        this.reset();
        const own = this.gesture;
        this.update(null);
        await tick();
        if (this.gesture === own) this.easeFrom(before, null);
    }

    // #endregion

    // #region Actions - Room

    private makeRoom(next: Lift | null, instant = false): void {
        const page = this.shownPage;
        const room = new Map<HTMLElement, number>();
        const gap = next?.aim?.gap;
        if (next && gap && !next.refusal && page) {
            const list = [...page.querySelectorAll<HTMLElement>("[data-list-section]")].find(
                (element) =>
                    TabPlacement.named(element.dataset.listSection) === gap.section &&
                    (element.dataset.listFolder || null) === gap.folderId,
            );
            if (list && !gap.section.isGrid) {
                const rows = [...list.querySelectorAll<HTMLElement>(":scope > [data-row]")].filter(
                    (row) => row.offsetParent !== null,
                );
                const anchor = rows.find((row) => row.dataset.row === gap.beforeRowId);
                const last = rows.at(-1);
                const top = anchor ? anchor.offsetTop : last ? last.offsetTop + last.offsetHeight + 1 : list.offsetTop;
                for (const [element, at] of SidebarLiftGeometry.layoutOf(page))
                    if (at.top >= top - 0.5) room.set(element, next.room);
            }
        }
        for (const element of this.roomy) if (!room.has(element)) SidebarLiftGeometry.shift(element, 0, instant);
        for (const [element, slot] of room) SidebarLiftGeometry.shift(element, slot, instant);
        this.roomy = [...room.keys()];
    }

    private easeFrom(before: RowPositions, next: Lift | null): void {
        const held = new Set(this.roomy);
        for (const [element, at] of SidebarLiftGeometry.layoutOf(this.shownPage)) {
            const from = before.get(element);
            if (!from) continue;
            SidebarLiftGeometry.shift(element, Math.abs(from.top - at.top) < 0.5 ? 0 : from.top - at.top, true);
            held.add(element);
        }
        this.roomy = [...held];
        this.makeRoom(next);
    }

    // #endregion
}
