import type { SpaceBoardCarry, SpaceBoardDrag } from "./SpaceBoardDrag.svelte";

/**
 * Which cards lie on a group's card, as the board lays them out now, as the
 * Mac's `BrowserSpaceBoardTrays`: every group of more than one Space, less a
 * carried Sub-Space that came out of it, and with a carried Space that stands
 * among its cards to join it. A group's card lies behind its primary's card,
 * so each Sub-Space's card stacks just above its primary's and lies on it.
 */
export class SpaceBoardTrays {
    // #region Variables

    /** The groups as they stand, each primary first. */
    private readonly groups: readonly (readonly string[])[];

    /** Where each Space stands in the order the board lays out. */
    private readonly places: ReadonlyMap<string, number>;

    private readonly carry: SpaceBoardCarry | null;

    /** The primary of the group the carried Space would join, or null. */
    private readonly joining: string | null;

    // #endregion

    // #region Constructors

    public constructor(
        groups: readonly (readonly string[])[],
        carry: SpaceBoardCarry | null,
        joining: string | null,
        order: readonly string[],
    ) {
        this.groups = groups.map((group) => {
            if (!carry) return group;
            if (joining !== null && group[0] === joining) return [...group, carry.liftedId];
            if (!(carry.isOut || joining !== null) || carry.group?.[0] !== group[0]) return group;
            return group.filter((id) => id !== carry.liftedId);
        });
        const places = new Map<string, number>();
        order.forEach((id, index) => {
            if (!places.has(id)) places.set(id, index);
        });
        this.places = places;
        this.carry = carry;
        this.joining = joining;
    }

    // #endregion

    // #region Actions - Reading

    /** How many cards lie on the group's card behind `spaceId`, its own included, or null when it leads no group of more. */
    public members(spaceId: string): number | null {
        const group = this.groups.find((candidate) => candidate[0] === spaceId);
        return group && group.length > 1 ? group.length : null;
    }

    /** How far a carried Sub-Space is pulled past the group of `spaceId`, or all the way where a carried Space would join it. */
    public strain(spaceId: string, drag: SpaceBoardDrag): number {
        if (this.joining === spaceId) return 1;
        return this.carry?.group?.[0] === spaceId && !this.carry.isOut ? drag.groupStrain : 0;
    }

    /**
     * Where the card of `spaceId` stacks while it lies in its place: each card
     * below the one before it, so the first lies on top as the cards are
     * dealt, and a Sub-Space just above its primary, on its group's card.
     */
    public restingLayer(spaceId: string): number {
        const own = this.places.get(spaceId) ?? 0;
        const group = this.groups.find((candidate) => candidate.includes(spaceId));
        const primary = group?.[0];
        const place = primary === undefined ? undefined : this.places.get(primary);
        if (primary === undefined || primary === spaceId || place === undefined) return -own;
        return -place + 0.5;
    }

    // #endregion
}
