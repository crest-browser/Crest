<script lang="ts">
    import { untrack } from "svelte";

    import { motion } from "@crest/design";

    import { Timed } from "../animation/Timed";
    import type { Session } from "../Session";
    import { EmbeddedPageModel } from "./EmbeddedPageModel.svelte";

    /**
     * A page embedded in its card. Asleep beneath its still while a slide brings
     * the card on screen, the embed stands unseen, which the engine takes as the
     * page hidden, so the page neither draws nor gives up its place: it wakes in
     * the same embedding as the strip lands, and its drawing from then on is that
     * embedding's, which the engine pictures it from.
     */
    let {
        session,
        pageId,
        passive,
        asleep = false,
    }: {
        session: Session;
        pageId: string | null;
        passive: boolean;
        asleep?: boolean;
    } = $props();

    const model = new EmbeddedPageModel(
        untrack(() => session),
        {
            get pageId() {
                return pageId;
            },
            get passive() {
                return passive;
            },
        },
    );
</script>

{#if model.currentSurface}
    {#key model.currentSurface.page}
        <embed
            bind:this={model.element}
            class="page-frame"
            class:page-frame-fullscreen={model.isFullscreen}
            type="application/x-chromium-surface-embed"
            data-content-id={model.currentSurface.content}
            tabindex={-1}
            style:opacity={model.revealed ? 1 : 0}
            style:transition={Timed.transitionStyle("opacity", motion.contentReveal)}
            style:visibility={asleep ? "hidden" : undefined}
        />
    {/key}
{/if}
