<script lang="ts">
    import { untrack } from "svelte";

    import { SidebarLabel, TextFormat } from "@crest/contracts";

    import { presence, type Timing } from "../motion";
    import { RowMotion } from "./RowMotion";
    import { SplitColumnLayout } from "./SplitColumnLayout";
    import type { SplitDividerDraft } from "./SplitDividerDraft.svelte";

    /**
     * BrowserSplitCardResizeHandle: the gap between two cards, which overhangs
     * each by a little so it is comfortable to take without covering either,
     * with a capsule that stays visible at rest. A drag measures the pointer's
     * whole travel from where it began, and arrow keys step it as a complete
     * resize each.
     */
    let {
        index,
        interactive,
        shows,
        draft,
        transition,
    }: {
        index: number;
        interactive: boolean;
        shows: boolean;
        draft: SplitDividerDraft;
        transition: Timing;
    } = $props();

    const text = new TextFormat();
    const active = $derived(draft.active === index);

    // A divider that goes fades on the row's motion as it last stood with it,
    // as a leaving child keeps the props it last had.
    let shownTransition = untrack(() => transition);
    $effect(() => {
        shownTransition = transition;
    });
    const leaving = () => ({ pose: { opacity: 0 }, timing: shownTransition });
</script>

<div class="split-divider" in:presence={{ pose: { opacity: 0 }, timing: transition }} out:RowMotion.liftOut={leaving()}>
    {#if shows}
        <!-- svelte-ignore a11y_no_noninteractive_tabindex, a11y_no_noninteractive_element_interactions -->
        <div
            class={["split-divider-handle", active && "active"]}
            style:width="{SplitColumnLayout.handleHitWidth}px"
            style:left="{(SplitColumnLayout.gap - SplitColumnLayout.handleHitWidth) / 2}px"
            role="separator"
            aria-orientation="vertical"
            aria-label={SidebarLabel.resizeColumns.text}
            aria-valuetext={text.format(SidebarLabel.dividerPosition.text, [index + 1])}
            tabindex={interactive ? 0 : -1}
            onpointerdown={(event) => interactive && draft.begin(index, event)}
            onpointermove={(event) => draft.move(event)}
            onpointerup={(event) => draft.release(event)}
            onpointercancel={(event) => draft.cancel(event)}
            onlostpointercapture={(event) => draft.cancel(event)}
            onkeydown={(event) => interactive && draft.step(index, event)}
        >
            <span class="split-divider-indicator" aria-hidden="true"></span>
        </div>
    {/if}
</div>
