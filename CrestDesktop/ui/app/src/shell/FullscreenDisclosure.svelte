<script lang="ts">
    import type { PageFullscreen } from "./PageFullscreen";

    const { fullscreen }: { fullscreen: PageFullscreen } = $props();
</script>

{#if fullscreen.origin}
    <div class="fullscreen-disclosure" role="status">
        <strong>{fullscreen.title}</strong>
        <span class="fullscreen-origin" dir="ltr">{fullscreen.origin}</span>
        <span>{fullscreen.instruction}</span>
    </div>
{/if}

<style>
    .fullscreen-disclosure {
        position: absolute;
        z-index: 20;
        inset-block-start: var(--crest-space-extraExtraLarge);
        inset-inline: 0;
        display: grid;
        gap: var(--crest-space-extraExtraSmall);
        inline-size: min(520px, calc(100% - 2 * var(--crest-space-extraExtraLarge)));
        margin-inline: auto;
        padding: var(--crest-space-medium) var(--crest-space-extraLarge);
        border-radius: var(--crest-radius-panel);
        color-scheme: dark;
        color: var(--paper);
        background: var(--crest-flyout);
        box-shadow: var(--crest-elevation-panel);
        font: var(--crest-type-note);
        text-align: center;
        pointer-events: none;
        user-select: none;
    }

    .fullscreen-disclosure strong {
        font: var(--crest-type-control-title);
    }

    .fullscreen-origin {
        overflow: hidden;
        text-overflow: ellipsis;
        white-space: nowrap;
    }
</style>
