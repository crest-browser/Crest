<script lang="ts">
    import type { SettingsRow } from "@crest/contracts";

    import BannerLayers from "../shell/SpaceBanner/BannerLayers.svelte";
    import SymbolIcon from "../SymbolIcon.svelte";
    import type { DesktopSettingsPage } from "./DesktopSettingsPage.svelte";

    let { row, page }: { row: SettingsRow; page: DesktopSettingsPage } = $props();
    const frame = $derived(page.picture);
    const width = 268;
    const height = (width * 9) / 16;
</script>

<div class="settings-row" data-picture-preview>
    {#if frame}
        <div
            class="preview"
            role="img"
            aria-label={row.title}
            style:padding="{frame.border}px"
            style:border-radius="{frame.radius}px"
        >
            {#if frame.space && frame.border}
                <BannerLayers
                    branding={frame.space.look}
                    paint={frame.space.paint}
                    width={width + 2 * frame.border}
                    height={height + 2 * frame.border}
                />
            {/if}
            <div
                class="video"
                style:width="{width}px"
                style:height="{height}px"
                style:border-radius="{Math.max(0, frame.radius - frame.border)}px"
            >
                <SymbolIcon name="play.rectangle" size={26} />
            </div>
        </div>
    {/if}
</div>

<style>
    .preview {
        position: relative;
        margin: auto;
        overflow: hidden;
        background: var(--settings-canvas);
    }

    .video {
        position: relative;
        display: grid;
        place-items: center;
        background: var(--crest-charcoal);
        color: var(--crest-paper);
    }
</style>
