<script lang="ts">
    import { motion as tokens } from "@crest/design";

    import SymbolIcon from "../../SymbolIcon.svelte";
    import { InfoBarStackModel } from "./InfoBarStackModel.svelte";
    import type { WindowInfoBars } from "./WindowInfoBars.svelte";

    /** The engine's bars over one page, as the Mac's `BrowserEngineInfoBarStack` (`InfoBarStackModel`). */
    let { bars, pageId }: { bars: WindowInfoBars; pageId: string } = $props();

    const model = new InfoBarStackModel({
        get bars() {
            return bars;
        },
        get pageId() {
            return pageId;
        },
    });
</script>

<div class="info-bars">
    {#each model.shown as bar (bar.infoBarId)}
        <div
            class="info-bar engine-info-bar"
            role="status"
            data-testid="engine-info-bar"
            in:model.fromTop={tokens.feedbackPresentation}
            out:model.fromTop={tokens.dismissal}
        >
            <SymbolIcon name="info.circle" size={15} class="info-mark" />
            <span class="message" role="status">{bar.message}</span>
            {#if bar.cancelLabel}
                <button type="button" class="bar-button" onclick={() => model.cancel(bar)}>{bar.cancelLabel}</button>
            {/if}
            {#if bar.acceptLabel}
                <button type="button" class="bar-button prominent" onclick={() => model.accept(bar)}>
                    {bar.acceptLabel}
                </button>
            {/if}
            {#if bar.minimizable}
                <button
                    type="button"
                    class="glyph-button"
                    title={model.minimizeHint}
                    aria-label={model.minimizeLabel}
                    onclick={() => model.minimize(bar)}
                >
                    <SymbolIcon name="chevron.up" size={13} strokeWidth={2} />
                </button>
            {/if}
            {#if bar.closeable}
                <button
                    type="button"
                    class="glyph-button"
                    aria-label={model.dismissLabel}
                    onclick={() => model.dismiss(bar)}
                >
                    <SymbolIcon name="xmark" size={12} strokeWidth={2} />
                </button>
            {/if}
        </div>
    {/each}
</div>

<style>
    .info-bars {
        position: absolute;
        inset: 0 0 auto;
        display: flex;
        flex-direction: column;
        align-items: center;
        gap: 8px;
        padding: var(--crest-space-medium);
        pointer-events: none;
    }

    .info-bar {
        display: flex;
        align-items: center;
        gap: 8px;
        width: 100%;
        max-width: 640px;
        box-sizing: border-box;
        padding: 10px 14px;
        border-radius: var(--crest-radius-card);
        border: 0.5px solid var(--flyout-edge);
        background: var(--prompt-surface);
        box-shadow: 0 8px 24px rgb(0 0 0 / 0.18);
        color: var(--prompt-ink);
        font: 400 12px var(--crest-font-system);
        pointer-events: auto;
        -webkit-app-region: no-drag;
    }

    .info-bar :global(.info-mark) {
        flex: none;
        color: var(--prompt-ink-secondary);
    }

    .message {
        flex: 1 1 auto;
        display: -webkit-box;
        overflow: hidden;
        -webkit-line-clamp: 3;
        line-clamp: 3;
        -webkit-box-orient: vertical;
        line-height: 1.35;
    }

    .bar-button {
        flex: none;
        height: 22px;
        padding: 0 10px;
        border-radius: 6px;
        background: color-mix(in srgb, var(--prompt-ink) 10%, transparent);
        color: var(--prompt-ink);
        font: inherit;
    }

    .bar-button.prominent {
        background: rgb(var(--crest-accent-light));
        color: rgb(255 255 255);
    }

    .bar-button:hover,
    .glyph-button:hover {
        filter: brightness(1.12);
    }

    .bar-button:active,
    .glyph-button:active {
        filter: brightness(0.92);
    }

    .glyph-button {
        flex: none;
        display: grid;
        place-items: center;
        width: 24px;
        height: 24px;
        border-radius: 12px;
        color: var(--prompt-ink-secondary);
    }

    .glyph-button:hover {
        background: var(--site-tile-hover);
    }
</style>
