<script lang="ts" module>
    import type { Timing } from "../motion";

    /** What the row hands each card it draws. */
    export interface ColumnCard {
        /** Whether the card is the one the window's chrome speaks for. */
        readonly focused: boolean;
        /** How the card moves into the place the row gives it. */
        readonly transition: Timing;
    }

    type Member = {
        readonly key: string;
        readonly tabId: string;
        readonly fraction: number;
        readonly width: number | undefined;
    };
    type Placeholder = { readonly key: string; readonly fraction: number; readonly width: number | undefined };
    type Gap = { readonly key: string; readonly divider: number | null };
    type Entry = Member | Placeholder | Gap;
</script>

<script lang="ts">
    import { type Snippet, untrack } from "svelte";

    import type { BrandColor } from "@crest/contracts";
    import { motion as tokens } from "@crest/design";

    import { css } from "../branding";
    import { presence } from "../motion";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { CardIdentities } from "./CardIdentities";
    import { useCardsSnap } from "./cards-snap";
    import { usePointerHeld } from "./pointer-hold";
    import { liftOut, RowMotion } from "./row-motion";
    import type { SpaceCards } from "./SpaceCards";
    import { useSplitDropIndex } from "./split-drop";
    import { SplitColumnLayout } from "./SplitColumnLayout";
    import SplitDivider from "./SplitDivider.svelte";
    import { SplitDividerDraft } from "./SplitDividerDraft.svelte";
    import type { WindowSplitColumns } from "./WindowSplitColumns";

    /**
     * The Mac's BrowserSplitColumnsView: the cards a window shows for a Space in
     * a row, a Split View's members side by side or a tab alone, with the page
     * frame's gap between them and a divider in each gap. Widths are the
     * columns' shares of the row once the gaps are paid for, none narrower than
     * the minimum, as flexible boxes lay them out, and a row too narrow for every
     * card clips. A card joining, leaving or moving settles with the row's
     * motion; another tab shown alone lands at once, as a tab switch does; a
     * resize tracks the pointer and keeps its shares once, on release. The card
     * the window's chrome speaks for wears the Space's colour while there is
     * more than one.
     */
    let {
        splitColumns,
        cards,
        focusedTabId,
        accent,
        interactive,
        onFocus,
        renderCard,
        children,
    }: {
        splitColumns: WindowSplitColumns;
        cards: SpaceCards;
        focusedTabId: string | null;
        accent: BrandColor;
        /** Whether the row is the window's own, which focuses and resizes, rather than another Space's in passing. */
        interactive: boolean;
        /** Makes a card the focused one; `byPointer` when the pointer only moved onto it. */
        onFocus: (tabId: string, byPointer: boolean) => void;
        renderCard: Snippet<[tabId: string, card: ColumnCard]>;
        /** What layers over the whole row, such as the window's notices. */
        children?: Snippet;
    } = $props();

    const identities = new CardIdentities();
    const identity = $derived.by(() => {
        const keys = identities.cards(cards.tabIds);
        return { keys, settles: identities.settles };
    });
    const held = $derived(usePointerHeld());
    const snaps = $derived(useCardsSnap());
    let row = $state<HTMLDivElement>();

    let rowWidth = $state(0);
    const draft = untrack(() => new SplitDividerDraft(splitColumns));
    $effect.pre(() => draft.update(cards, rowWidth, interactive));
    const dragged = $derived(draft.sharesFor(cards));
    const shares = $derived(dragged ?? cards.shares);

    // Where a lift from the sidebar would join the cards: a column of the
    // width the card will have, drawn before it lands.
    const placeholder = $derived.by(() => {
        const aimed = useSplitDropIndex(splitColumns.windowId);
        return interactive && aimed !== null && aimed <= cards.tabIds.length ? aimed : null;
    });
    const slotShares = $derived(placeholder === null ? shares : SplitColumnLayout.inserting(placeholder, shares));
    const widths = $derived(rowWidth > 0 ? SplitColumnLayout.widths(rowWidth, slotShares) : []);
    const several = $derived(cards.tabIds.length > 1);

    // The row's slots: each member's card, and the drop column where a lift
    // aims; and between each two, the gap a divider stands in, which belongs
    // to the slot before it.
    const entries = $derived.by(() => {
        const slots = cards.tabIds.map((id, member) => ({ id, member }));
        if (placeholder !== null) slots.splice(placeholder, 0, { id: "", member: -1 });
        const drawn: Entry[] = [];
        for (let index = 0; index < slots.length; index++) {
            const { id, member } = slots[index];
            const last = drawn.at(-1);
            if (last)
                drawn.push({
                    key: `divider-${last.key}`,
                    divider: placeholder === null ? member - 1 : null,
                });
            const fraction = slotShares[index] ?? 1;
            const width = widths[index];
            if (id) drawn.push({ key: identity.keys.get(id) ?? id, tabId: id, fraction, width });
            else drawn.push({ key: "placeholder", fraction, width });
        }
        return drawn;
    });
    const layout = $derived(
        entries.map((entry) => `${entry.key} ${"width" in entry ? (entry.width ?? entry.fraction) : ""}`).join(),
    );

    // A change of members settles with the row's motion, or lands at once for a
    // tab switch, and so does the drop column opening, moving and closing;
    // anything else that moves the cards moves them with the window's chrome.
    // A drag holding the pointer moves them at once, and so does the sidebar
    // taking its seat or leaving it, the page's edge following the sidebar's (`cards-snap.ts`).
    // The row settles its motion for each change before Svelte draws it, and
    // measures what the change moves, which it moves once drawn (`row-motion.ts`).
    let drawn: { members: readonly string[]; placeholder: number | null } = { members: [], placeholder: null };
    const instant: Timing = { duration: 0 };
    let transition = $state.raw<Timing>(tokens.chrome);
    let measured = $state(0);
    const motion = new RowMotion();
    $effect.pre(() => {
        const members = cards.tabIds;
        const aimed = placeholder;
        const dragging = dragged !== null;
        const pointerHeld = held;
        const snapping = snaps;
        const { settles } = identity;
        void layout;
        untrack(() => {
            const membersChanged = !SplitColumnLayout.sameMembers(drawn.members, members);
            const placeholderChanged = drawn.placeholder !== aimed;
            drawn = { members, placeholder: aimed };
            transition = dragging
                ? instant
                : membersChanged
                  ? settles
                      ? tokens.collection
                      : instant
                  : placeholderChanged
                    ? tokens.collection
                    : pointerHeld || snapping
                      ? instant
                      : tokens.chrome;
            motion.measure(row);
            measured += 1;
        });
    });
    $effect(() => {
        void measured;
        untrack(() => motion.settle(transition));
    });
</script>

{#snippet member(entry: Entry)}
    {@const slot = entry as Member}
    {@const focused = slot.tabId === focusedTabId}
    <!-- A press in a card, or its page taking the keys, focuses it, and the event goes on to the page. -->
    <!-- svelte-ignore a11y_no_static_element_interactions -->
    <div
        class={`page-column${focused ? " focused" : ""}`}
        data-tab-id={slot.tabId}
        style:flex-basis={slot.width === undefined ? undefined : `${slot.width}px`}
        style:flex-grow={slot.width === undefined ? slot.fraction : 0}
        in:presence={{ pose: { opacity: 0 }, timing: tokens.collection }}
        out:liftOut={{ pose: { opacity: 0 }, timing: tokens.collection }}
        onpointerdowncapture={() => interactive && onFocus(slot.tabId, false)}
        onfocusincapture={() => interactive && onFocus(slot.tabId, false)}
        onpointerenter={() => interactive && onFocus(slot.tabId, true)}
    >
        {@render renderCard(slot.tabId, { focused, transition })}
    </div>
{/snippet}

{#snippet dropColumn(entry: Entry)}
    {@const slot = entry as Placeholder}
    <!-- The drag that summoned it owns every event, so the column takes none. -->
    <div
        class="page-column page-placeholder"
        style:flex-basis={slot.width === undefined ? undefined : `${slot.width}px`}
        style:flex-grow={slot.width === undefined ? slot.fraction : 0}
        aria-label="Add to Split View"
        in:presence={{ pose: { opacity: 0 }, timing: tokens.collection }}
        out:liftOut={{ pose: { opacity: 0 }, timing: tokens.collection }}
    >
        <div class="page-placeholder-card">
            <SymbolIcon name="rectangle.split.2x1" size={22} strokeWidth={1.5} />
            <span>Add to Split View</span>
        </div>
    </div>
{/snippet}

{#snippet gap(entry: Entry)}
    {@const divider = (entry as Gap).divider}
    <SplitDivider
        index={divider ?? 0}
        interactive={interactive && !held && divider !== null}
        shows={divider !== null}
        {draft}
        {transition}
    />
{/snippet}

<!-- The focused card's ring, in the Space's colour, is its outline (styles.css). -->
<div
    bind:this={row}
    bind:clientWidth={rowWidth}
    class={`page-columns${several || placeholder !== null ? " split" : ""}${several ? " several" : ""}`}
    style:--split-accent={css(accent, 0.9)}
    role={several ? "group" : undefined}
    aria-label={several ? "Split View Columns" : undefined}
>
    <!-- Each slot and gap is the row's own child, so what comes and goes with it plays as it does. -->
    {#each entries as entry (entry.key)}
        {@render ("divider" in entry ? gap : "tabId" in entry ? member : dropColumn)(entry)}
    {/each}
    {@render children?.()}
</div>
