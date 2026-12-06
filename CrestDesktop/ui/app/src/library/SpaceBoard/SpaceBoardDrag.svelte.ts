import { SpaceBoardMetrics } from "./SpaceBoardMetrics";

// #region Types

/** A card carried along the board, with the cards that go with it (Mac `BrowserSpaceBoardDrag.Carry`). */
export interface SpaceBoardCarry {
    /** The Spaces carried together, in order: a whole group, or one Space. */
    readonly ids: readonly string[];
    /** The Space whose card was picked up. */
    readonly liftedId: string;
    /** The group the carried Sub-Space belongs to, while one is carried, in order, its primary first. */
    readonly group: readonly string[] | null;
    /** Where the carried cards' first place was in the order. */
    readonly startIndex: number;
    /** Where the pointer was across the window. */
    readonly startX: number;
    /** How far the board had scrolled. */
    readonly startScroll: number;
    /** How far apart one card's place is from the next's. */
    readonly stride: number;
    /** The Spaces' order without the carried cards, grouped. */
    readonly others: readonly (readonly string[])[];
    /** Whether the carried Space may join another group: a Space on its own, or a Sub-Space once out of its group. */
    readonly joinsGroups: boolean;
    /** Whether the carried Sub-Space has been pulled out of its group. */
    readonly isOut: boolean;
}

/**
 * What a card let go of leaves to do (Mac `BrowserSpaceBoardDrag.Placement`):
 * the Spaces' new order, and whether the Sub-Space carried must first be
 * separated from its group, or the Space carried join the group whose
 * primary `joins` names.
 */
export interface SpaceBoardPlacement {
    readonly order: readonly string[];
    readonly separates: string | null;
    readonly joins: string | null;
}

// #endregion

/**
 * What the person drags across the Space manager that is not a sidebar row,
 * and where it would land, as the Mac's `BrowserSpaceBoardDrag`: a Space's
 * card to a new place in the order. Tabs and folders drag with the sidebar's
 * own lift, card to card. Every location is the window's.
 *
 * A card carried along the board is the card itself, following the pointer,
 * while the others make room. Cards stand a fixed `stride` apart, so where it
 * would land follows from how far it has travelled, the board's scrolling
 * included. A group's primary carries its whole group. A Sub-Space stays
 * among its group's Sub-Spaces, held back as it is pulled past them, until
 * pulled far enough to come out, and a Sub-Space let go outside its group
 * asks to be separated first. A Space on its own, or a Sub-Space that came
 * out, let go between another group's cards asks to join that group.
 */
export class SpaceBoardDrag {
    // #region Variables

    /** Where the pointer is across the window. */
    public location = $state(0);

    /** The order the Spaces would take, while a card is carried. */
    public spaceOrder = $state.raw<readonly string[] | null>(null);

    /** The card carried along the board. */
    public carry = $state.raw<SpaceBoardCarry | null>(null);

    /** How far the carried cards stand from where they were picked up, held back as a Sub-Space is pulled past its group. */
    public carriedTravel = $state(0);

    /** How far a carried Sub-Space is pulled past its group, from 0 to 1, where it comes out. */
    public groupStrain = $state(0);

    /** The cards let go a moment ago, which stay above the others until they lie in their places. */
    public settlingIds = $state.raw<ReadonlySet<string>>(new Set());

    /** How far the board has scrolled, as it last reported. */
    public scroll = 0;

    public get isDragging(): boolean {
        return this.carry !== null;
    }

    /** The primary of the group the carried card stands among and would join if let go there, or null. */
    public get joiningGroup(): string | null {
        return this.placement?.joins ?? null;
    }

    /**
     * Where a carried card would leave the Spaces: a group in its new order,
     * a Sub-Space among its group's or else separated from it first, and a
     * Space let go between another group's cards joining that group.
     */
    private get placement(): SpaceBoardPlacement | null {
        const { carry, spaceOrder: order } = this;
        if (!carry || !order) return null;
        const index = order.indexOf(carry.liftedId);
        if (carry.ids.length !== 1 || index < 0) return { order, separates: null, joins: null };
        if (carry.group) {
            const primary = Math.max(order.indexOf(carry.group[0]), 0);
            if (index > primary && index <= primary + carry.group.length - 1)
                return { order, separates: null, joins: null };
        }
        const host = carry.joinsGroups ? SpaceBoardDrag.groupAround(index, carry.others) : null;
        if (host) return { order, separates: null, joins: host[0] };
        return { order, separates: carry.group ? carry.liftedId : null, joins: null };
    }

    // #endregion

    // #region Actions - Dragging

    /**
     * Picks up the card of `spaceId` with the pointer at `x`, where `groups`
     * are the Spaces' groups in order and `stride` how far apart the cards
     * stand. A group's primary takes its group along. A Space that
     * `joinsGroups` may be let go into another group.
     */
    public pickUp(
        spaceId: string,
        x: number,
        groups: readonly (readonly string[])[],
        stride: number,
        joinsGroups: boolean,
    ): void {
        const group = groups.find((candidate) => candidate.includes(spaceId));
        if (!group) return;
        const isSubSpace = group[0] !== spaceId;
        const ids = isSubSpace ? [spaceId] : group;
        const order = groups.flat();
        const startIndex = order.indexOf(ids[0]);
        if (startIndex < 0) return;
        const others = groups
            .map((candidate) => candidate.filter((id) => !ids.includes(id)))
            .filter((candidate) => candidate.length > 0);
        this.location = x;
        this.carry = {
            ids,
            liftedId: spaceId,
            group: isSubSpace ? group : null,
            startIndex,
            startX: x,
            startScroll: this.scroll,
            stride,
            others,
            joinsGroups: joinsGroups && ids.length === 1,
            isOut: false,
        };
        this.carriedTravel = 0;
        this.groupStrain = 0;
        this.spaceOrder = order;
    }

    /** Follows the pointer to `x` and works out where the carried card would land. */
    public move(x: number): void {
        if (!this.carry) return;
        this.location = x;
        this.follow();
    }

    /** Takes how far the board has scrolled, which carries a card along with it. */
    public scrolled(scroll: number): void {
        if (scroll === this.scroll) return;
        this.scroll = scroll;
        if (this.isDragging) this.move(this.location);
    }

    /** Lets the carried card go and answers whose card it was, with where it leaves the Spaces. */
    public end(): { readonly spaceId: string; readonly placement: SpaceBoardPlacement | null } | null {
        const { carry, placement } = this;
        this.cancel();
        if (!carry) return null;
        this.settlingIds = new Set([...this.settlingIds, ...carry.ids]);
        return { spaceId: carry.liftedId, placement };
    }

    /** Whether the card of `spaceId` was let go and is still settling into its place. */
    public isSettling(spaceId: string): boolean {
        return this.settlingIds.has(spaceId);
    }

    /** Takes the cards let go off the top once they lie in their places. */
    public finishSettling(): void {
        this.settlingIds = new Set();
    }

    public cancel(): void {
        this.spaceOrder = null;
        this.carry = null;
        this.carriedTravel = 0;
        this.groupStrain = 0;
    }

    // #endregion

    // #region Actions - Carrying

    /** How far the card of `spaceId` stands from its place in the order the board lays out now, or null when not carried. */
    public carriedOffset(spaceId: string): number | null {
        const { carry, spaceOrder: order } = this;
        if (!carry || !carry.ids.includes(spaceId) || !order) return null;
        const index = order.indexOf(carry.ids[0]);
        if (index < 0) return null;
        return this.carriedTravel - (index - carry.startIndex) * carry.stride;
    }

    /**
     * Moves the carried cards as far as the pointer and the board's scrolling
     * have taken them, held back past a Sub-Space's group until they come out
     * of it, and puts them at the nearest place they may take.
     */
    private follow(): void {
        const current = this.carry;
        if (!current) return;
        let carry = current;
        const travel = this.location - carry.startX + this.scroll - carry.startScroll;
        const wanted = carry.startIndex + travel / carry.stride;
        let shown = wanted;
        const own = SpaceBoardDrag.places(carry);
        if (carry.group && !carry.isOut && own.length > 0) {
            const first = own[0];
            const last = own[own.length - 1];
            const past = Math.max(first - wanted, wanted - last, 0);
            if (past > SpaceBoardMetrics.groupBreakaway) {
                carry = { ...carry, isOut: true };
            } else {
                this.groupStrain = past / SpaceBoardMetrics.groupBreakaway;
                shown =
                    Math.min(Math.max(wanted, first), last) +
                    (wanted < first ? -1 : 1) * past * SpaceBoardMetrics.groupGive;
            }
        }
        if (carry.isOut) this.groupStrain = 0;
        if (carry !== current) this.carry = carry;
        this.carriedTravel = (shown - carry.startIndex) * carry.stride;
        const places = SpaceBoardDrag.places(carry);
        const index = places.reduce(
            (best, place) => (Math.abs(place - shown) < Math.abs(best - shown) ? place : best),
            places[0] ?? carry.startIndex,
        );
        const others = carry.others.flat();
        const order = [...others];
        order.splice(Math.min(index, others.length), 0, ...carry.ids);
        const before = this.spaceOrder;
        if (!before || before.length !== order.length || before.some((id, at) => id !== order[at]))
            this.spaceOrder = order;
    }

    /** The group of more than one Space whose cards stand on both sides of the place `index` among `groups`, or null. */
    private static groupAround(index: number, groups: readonly (readonly string[])[]): readonly string[] | null {
        let start = 0;
        for (const group of groups) {
            if (index > start && index < start + group.length) return group;
            start += group.length;
        }
        return null;
    }

    /**
     * The places the carried cards may take, by where the first of them would
     * stand in the order: among its group's Sub-Spaces for a Sub-Space that
     * stays in it, and between the groups for a group or a Sub-Space that
     * came out, its own group's places included. A Space that may join a
     * group may also stand between another group's cards.
     */
    private static places(carry: SpaceBoardCarry): readonly number[] {
        let between = [0];
        const among: number[] = [];
        let count = 0;
        for (const group of carry.others) {
            if (group.length > 1 && group[0] !== carry.group?.[0]) {
                for (let place = count + 1; place < count + group.length; place++) among.push(place);
            }
            count += group.length;
            between.push(count);
        }
        if (carry.joinsGroups) between = SpaceBoardDrag.sortedUnion(between, among);
        const group = carry.group;
        if (!group) return between;
        // The group's own places: right after its primary up to its end.
        let start = 0;
        for (const other of carry.others) {
            if (other[0] === group[0]) break;
            start += other.length;
        }
        const own: number[] = [];
        for (let place = start + 1; place <= start + group.length - 1; place++) own.push(place);
        return carry.isOut ? SpaceBoardDrag.sortedUnion(between, own) : own;
    }

    private static sortedUnion(first: readonly number[], second: readonly number[]): number[] {
        return [...new Set([...first, ...second])].sort((a, b) => a - b);
    }

    // #endregion
}
