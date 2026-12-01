<script lang="ts">
    import { TabEqualizerModel } from "./TabEqualizerModel.svelte";
    import type { TabStatusPresentation } from "./TabStatusPresentation.svelte";

    /**
     * Bars across a tab that follow the sound its page plays, as the Mac's
     * `BrowserTabEqualizer`, in the site's colour, under the tab's content
     * (`TabEqualizerModel`).
     */
    let { status, prominent = false }: { status: TabStatusPresentation; prominent?: boolean } = $props();

    const model = new TabEqualizerModel({
        get status() {
            return status;
        },
    });
</script>

<span
    class={["tab-equalizer", prominent && "prominent", model.stepsOnTheirOwn && "stepping"]}
    style:--bar-color={model.color}
    aria-hidden="true"
>
    {#each model.heights as height, index (index)}
        <span class="bar" style:--bar-height={height} style:--bar-index={index}></span>
    {/each}
</span>

<style>
    .tab-equalizer.tab-equalizer {
        position: absolute;
        inset: 0;
        z-index: 0;
        display: flex;
        align-items: flex-end;
        overflow: hidden;
        border-radius: inherit;
        opacity: 0.35;
        pointer-events: none;
    }

    .tab-equalizer.prominent {
        opacity: 0.6;
    }

    .bar {
        flex: 1 1 0;
        height: 100%;
        background: var(--bar-color);
        transform: scaleY(var(--bar-height));
        transform-origin: bottom;
        transition: transform 66ms linear;
    }

    /* Without a measure, each bar steps through heights of its own over a 2.4 s round. */
    .stepping .bar {
        animation: step 2.4s steps(8, jump-none) infinite;
        animation-delay: calc(var(--bar-index) * -0.37s);
    }

    @keyframes step {
        0%,
        100% {
            transform: scaleY(0.12);
        }
        25% {
            transform: scaleY(0.5);
        }
        50% {
            transform: scaleY(0.3);
        }
        75% {
            transform: scaleY(0.66);
        }
    }
</style>
