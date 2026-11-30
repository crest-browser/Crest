<script lang="ts">
    import { SetupLabel, type SetupWalkChip, type SetupWalkStep } from "@crest/contracts";
    import { motion as tokens } from "@crest/design";

    import { Timed } from "../animation/Timed";
    import { SetupPages } from "./SetupPages";
    import type { SetupWindowModel } from "./SetupWindowModel.svelte";

    /**
     * BrowserSetupStepChips: a numbered paper chip for each step. On the welcome
     * every chip is large, named and colored; in a step's header they are
     * compact, the steps reached colored, the open one named, lifted and a
     * little larger, the ones ahead plain paper. Pressing one opens its step.
     */
    let {
        chips,
        welcome = false,
        underlay = null,
        pages,
        model,
    }: {
        chips: readonly SetupWalkChip[];
        welcome?: boolean;
        underlay?: SetupWalkStep | null;
        pages: SetupPages;
        model: SetupWindowModel;
    } = $props();
    const grow = SetupPages.growChip;
    const tilts = SetupPages.tilts;
</script>

<div class={["setup-chips", welcome ? "welcome" : "compact"]} role="group" aria-label={SetupLabel.steps.text}>
    {#each chips as chip, index (chip.step.name)}
        <!-- The opening page's header is ready beneath the welcome before the sheet shrinks. -->
        {@const open = !welcome && (underlay ? chip.step === underlay : chip.isOpen)}
        {@const colored = welcome || (underlay ? open : chip.isReached)}
        {@const names = welcome || open}
        <button
            type="button"
            class={["setup-chip", open && "open", colored && "colored"]}
            aria-label={chip.step.title}
            aria-current={open ? "step" : undefined}
            data-testid="setup-step-{chip.step.name}"
            style:--chip-color="rgb({pages.paper(chip.step)})"
            style:--chip-tilt="{tilts[index % tilts.length]}deg"
            onclick={() => model.openStep(chip)}
        >
            <span class="setup-chip-number">{String(index + 1).padStart(2, "0")}</span>
            <!-- The open step's name comes in from the number, as the Mac's grows from the leading edge. -->
            {#if names}
                <span
                    class="setup-chip-title"
                    in:grow={{ timing: Timed.reducesMotion() ? { duration: 0 } : tokens.setupChips }}
                    out:grow={{ timing: Timed.reducesMotion() ? { duration: 0 } : tokens.setupChips }}
                >
                    {chip.step.title}
                </span>
            {/if}
        </button>
    {/each}
</div>
