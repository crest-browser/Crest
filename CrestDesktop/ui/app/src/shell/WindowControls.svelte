<script lang="ts" module>
    import { WindowFrameState } from "./WindowFrameState";

    /** Compatibility re-export for callers not yet moved to `WindowFrameState`. */
    export const useShellFrame = WindowFrameState.frameOf;

    /** Compatibility re-export for callers not yet moved to `WindowFrameState`. */
    export const useWindowIsCornerless = WindowFrameState.isCornerless;
</script>

<script lang="ts">
    import type { ShellTransport } from "@crest/core-client";

    /**
     * The window's minimize, maximize and close buttons, which the interface
     * draws since the title bar is the interface's; a full-screen window has none.
     */
    let { shell }: { shell: ShellTransport } = $props();

    const controls = new WindowFrameState(() => shell);
</script>

{#if !controls.frame.fullscreen}
    <div class={`window-controls${controls.frame.active ? "" : " inactive"}`}>
        <button
            class="window-control"
            aria-label={controls.minimizeLabel}
            title={controls.minimizeLabel}
            onclick={() => controls.minimize()}
        >
            {WindowFrameState.glyphs.minimize}
        </button>
        <button
            class="window-control"
            aria-label={controls.maximizeAriaLabel}
            title={controls.maximizeTitle}
            onclick={() => controls.maximize()}
        >
            {controls.maximizeGlyph}
        </button>
        <button
            class="window-control close"
            aria-label={controls.closeLabel}
            title={controls.closeLabel}
            onclick={() => controls.requestClose()}
        >
            {WindowFrameState.glyphs.close}
        </button>
    </div>
{/if}
