import { tick } from "svelte";

import { PageResizeHold } from "./PageResizeHold";
import { PointerHold } from "./PointerHold";
import type { SpaceCards } from "./SpaceCards";
import { SplitColumnLayout } from "./SplitColumnLayout";
import type { WindowSplitColumns } from "./WindowSplitColumns";

// #region Types

interface DividerPress {
    readonly index: number;
    readonly row: HTMLElement;
    readonly handle: HTMLElement;
    readonly pointerId: number;
    readonly start: number;
    readonly rowWidth: number;
    readonly widths: readonly number[];
    readonly direction: number;
    readonly releasePointer: () => void;
    readonly releasePages: () => void;
}

interface WidthSave {
    readonly groupId: string;
    readonly members: readonly string[];
    readonly shares: readonly number[];
}

// #endregion

/** The on-screen width transaction of a row and its ordered split members. */
export class SplitDividerDraft {
    // #region Variables

    private readonly saving: WindowSplitColumns;
    private cards: SpaceCards | null;
    private press: DividerPress | null;
    private pending: WidthSave | null;
    private savingNow: WidthSave | null;
    private drawn: WidthSave | null;

    /** The pressed divider, while the pointer owns it. */
    public active: number | null;

    // #endregion

    // #region Constructors

    /** Keeps local widths for a row and commits them through its window. */
    public constructor(saving: WindowSplitColumns) {
        this.saving = saving;
        this.cards = null;
        this.press = null;
        this.pending = null;
        this.savingNow = null;
        this.drawn = $state.raw<WidthSave | null>(null);
        this.active = $state<number | null>(null);
        $effect(() => () => this.dispose());
    }

    // #endregion

    // #region Actions - Drawing

    /** The current draft, if it still belongs to these cards in this order. */
    public sharesFor(cards: SpaceCards): readonly number[] | null {
        const drawn = this.drawn;
        return drawn && drawn.groupId === cards.groupId && SplitColumnLayout.sameMembers(drawn.members, cards.tabIds)
            ? drawn.shares
            : null;
    }

    /** Reconciles a new publication with the split the gesture began from. */
    public update(cards: SpaceCards): void {
        const before = this.cards;
        if (before === cards) return;
        if (before && (before.groupId !== cards.groupId || !SplitColumnLayout.sameMembers(before.tabIds, cards.tabIds)))
            this.dispose();
        this.cards = cards;
    }

    /** Gives up the divider when its viewport or input ownership changes mid-press. */
    public reconcileViewport(width: number, interactive: boolean): void {
        if (this.press && (!interactive || this.press.rowWidth !== width)) this.cancel();
    }

    private dispose(): void {
        this.endPress();
        this.cards = null;
        this.pending = null;
        this.savingNow = null;
        this.drawn = null;
    }

    // #endregion

    // #region Actions - Pointer

    /** Starts from the floor-resolved drawing at the moment the divider is grabbed. */
    public begin(index: number, event: PointerEvent & { currentTarget: HTMLElement }): void {
        const cards = this.cards;
        const handle = event.currentTarget;
        const row = handle.closest<HTMLElement>(".page-columns");
        if (!cards?.groupId || !row || event.button !== 0 || this.press || index >= cards.tabIds.length - 1) return;
        const rowWidth = row.clientWidth;
        if (SplitColumnLayout.budget(rowWidth, cards.tabIds.length) <= SplitColumnLayout.minimum * cards.tabIds.length)
            return;
        event.preventDefault();
        event.stopPropagation();
        handle.setPointerCapture(event.pointerId);
        this.press = {
            index,
            row,
            handle,
            pointerId: event.pointerId,
            start: event.clientX,
            rowWidth,
            widths: SplitColumnLayout.widths(rowWidth, this.sharesFor(cards) ?? cards.shares),
            direction: row.matches(":dir(rtl)") ? -1 : 1,
            releasePointer: PointerHold.shared.take(),
            releasePages: PageResizeHold.take(),
        };
        this.active = index;
    }

    /** Draws the pointer's full travel since the press. */
    public move(event: PointerEvent): void {
        const press = this.press;
        const cards = this.cards;
        if (!press || !cards || event.pointerId !== press.pointerId) return;
        if (press.rowWidth !== press.row.clientWidth) {
            this.cancel();
            return;
        }
        const delta = (event.clientX - press.start) * press.direction;
        this.drawn = this.adjusted(cards, press.widths, press.index, delta) ?? this.pending ?? this.savingNow;
    }

    /** Applies any final travel and commits one write. */
    public release(event: PointerEvent): void {
        if (event.pointerId !== this.press?.pointerId) return;
        this.move(event);
        if (!this.press) return;
        const final = this.drawn;
        this.endPress();
        if (final && final !== this.savingNow && final !== this.pending) this.save(final);
    }

    /** Puts the gesture back on pointer cancellation or unexpected loss of capture. */
    public cancel(event?: PointerEvent): void {
        if (!this.press || (event && event.pointerId !== this.press.pointerId)) return;
        this.endPress();
        this.drawn = this.pending ?? this.savingNow;
    }

    private endPress(): void {
        const press = this.press;
        if (!press) return;
        this.press = null;
        this.active = null;
        if (press.handle.hasPointerCapture(press.pointerId)) press.handle.releasePointerCapture(press.pointerId);
        press.releasePointer();
        press.releasePages();
    }

    // #endregion

    // #region Actions - Stepping and saving

    /** Draws one key step from the widths on screen, coalescing saves while one is in flight. */
    public step(index: number, event: KeyboardEvent & { currentTarget: HTMLElement }): void {
        const cards = this.cards;
        const row = event.currentTarget.closest<HTMLElement>(".page-columns");
        const move = event.keyCode === 0x27 ? 1 : event.keyCode === 0x25 ? -1 : 0;
        if (!cards?.groupId || !row || this.press || !move || index >= cards.tabIds.length - 1) return;
        event.preventDefault();
        const width = row.clientWidth;
        if (SplitColumnLayout.budget(width, cards.tabIds.length) <= SplitColumnLayout.minimum * cards.tabIds.length)
            return;
        const direction = row.matches(":dir(rtl)") ? -1 : 1;
        const widths = SplitColumnLayout.widths(width, this.sharesFor(cards) ?? cards.shares);
        const next = this.adjusted(cards, widths, index, move * direction * SplitColumnLayout.keyboardStep);
        if (next) this.save(next);
    }

    private adjusted(cards: SpaceCards, widths: readonly number[], index: number, delta: number): WidthSave | null {
        if (!cards.groupId || !delta) return null;
        const next = SplitColumnLayout.resize(widths, index, delta);
        const budget = widths.reduce((sum, width) => sum + width, 0);
        const baseline = widths.map((width) => width / budget);
        const shares = next.map((width) => width / budget);
        if (!SplitColumnLayout.sharesDiffer(baseline, shares)) return null;
        return { groupId: cards.groupId, members: cards.tabIds, shares };
    }

    private save(next: WidthSave): void {
        this.drawn = next;
        this.pending = next;
        void this.flush();
    }

    private async flush(): Promise<void> {
        const queued = this.pending;
        if (!queued || this.savingNow) return;
        this.savingNow = queued;
        this.pending = null;
        try {
            await this.saving.save(queued.groupId, queued.members, queued.shares);
            await tick();
        } finally {
            if (this.savingNow === queued) {
                this.savingNow = null;
                if (this.drawn === queued && !this.press) this.drawn = this.pending;
                void this.flush();
            }
        }
    }

    // #endregion
}
