<script lang="ts">
    import type { SettingsRow } from "@crest/contracts";

    import FolderArtwork from "../shell/FolderArtwork.svelte";
    import BannerLayers from "../shell/SpaceBanner/BannerLayers.svelte";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { LookAndFeelPreview } from "./LookAndFeelPreview.svelte";

    /**
     * The window Appearance changes, drawn small above its choices (`SettingsSurface.lookAndFeelPreview`), as
     * the Mac's BrowserLookAndFeelSidebarCrop: the window's Space, border and page, and a sidebar drawn with the
     * live sidebar's classes, so every choice shows here as it does in the window.
     */
    let { preview }: { row: SettingsRow; preview: LookAndFeelPreview } = $props();

    const space = $derived(preview.space);
    const folderTint = $derived(preview.css(LookAndFeelPreview.folderColor));
    const groupTint = $derived(preview.css(LookAndFeelPreview.groupColor));
</script>

{#snippet address()}
    <div class={["address-field", preview.inlinesPath && "one-line"]} style:--field-accent="var(--chrome-accent)">
        <span class="address-glyph"><SymbolIcon name="lock.fill" size={10} strokeWidth={2.5} /></span>
        <span class="address-summary">
            <span class="address-swap">
                <span class="address-domain">{LookAndFeelPreview.site}</span>
                {#if preview.shownPath}<span class="address-route">{preview.shownPath}</span>{/if}
            </span>
        </span>
    </div>
{/snippet}

<div
    class="look-preview"
    style:height="{LookAndFeelPreview.height}px"
    bind:clientWidth={preview.width}
    aria-hidden="true"
    data-testid="look-and-feel-preview"
>
    <div
        class={["look-preview-window", preview.classes]}
        style:--chrome-accent={preview.accent}
        style:--window-inset="{preview.windowInset}px"
        style:--page-corner="{preview.pageCorner}px"
        style:--tab-scale={preview.tabScale}
        style:--tab-content-scale={preview.tabContentScale}
        style:--pin-spacing="{preview.pinSpacing}px"
        style:--sidebar-spacing={preview.sidebarSpacing}
        style:--selected-paper-opacity={preview.selectedPaperOpacity}
        style:--pin-fill={preview.treatments.pinFill}
        style:--pin-glow={preview.treatments.pinGlow}
        style:--hover-fill={preview.treatments.hoverFill}
        style:--address-fill={preview.treatments.addressFill}
        style:--address-border={preview.treatments.addressBorder}
    >
        {#if preview.width > 0}
            <div class="look-preview-banner">
                <BannerLayers
                    branding={preview.paints.lookOf(space)}
                    paint={preview.paints.of(space)}
                    width={preview.width}
                    height={LookAndFeelPreview.height}
                />
            </div>
        {/if}
        <div class="look-preview-sidebar">
            {#if preview.addressInSidebar}{@render address()}{/if}
            <div class="look-preview-pins">
                {#each LookAndFeelPreview.pins as pin (pin.symbol)}
                    <div class={["pinned-tile", pin.selected && "selected", pin.unloaded && "unloaded"]}>
                        <span class="pin-fill" style:--pin-accent={preview.pinAccent(pin)}></span>
                        <span class="pin-ring" style:--pin-accent={preview.pinAccent(pin)}></span>
                        <span class="tab-icon"><SymbolIcon name={pin.symbol} size={16} /></span>
                    </div>
                {/each}
            </div>
            <div class="folder-section" style:--folder-tint={folderTint}>
                <div class="sidebar-row folder-row" style:--folder-tint={folderTint}>
                    <FolderArtwork
                        symbol="star.fill"
                        color={LookAndFeelPreview.folderColor}
                        tone={preview.paints.toneOf(space)}
                        expanded
                    />
                    <span class="row-title">{LookAndFeelPreview.folderTitle}</span>
                    <span class="folder-count">2</span>
                </div>
                <div class="tab-section" data-list-folder="preview">
                    <div class="sidebar-row tab-row selected look-preview-nested">
                        <span class="row-selection"></span>
                        <span class="tab-status-host"><SymbolIcon name="doc.text" size={16} /></span>
                        <span class="row-title">{LookAndFeelPreview.selectedTabTitle}</span>
                    </div>
                </div>
            </div>
            <div class="folder-section group" style:--folder-tint={groupTint}>
                <div class="sidebar-row folder-row group-row" style:--folder-tint={groupTint}>
                    <span class="row-title">{LookAndFeelPreview.groupTitle}</span>
                    <span class="folder-count">1</span>
                </div>
                <div class="tab-section" data-list-folder="preview">
                    <div class="sidebar-row tab-row unloaded look-preview-nested">
                        <span class="tab-status-host"><SymbolIcon name="globe" size={16} /></span>
                        <span class="row-title">{LookAndFeelPreview.unloadedTabTitle}</span>
                    </div>
                </div>
            </div>
        </div>
        <div class="look-preview-stage">
            {#if !preview.addressInSidebar}<div class="look-preview-topbar">{@render address()}</div>{/if}
            <div class="look-preview-page">
                <span class="look-preview-line wide"></span>
                <span class="look-preview-line"></span>
                <span class="look-preview-line short"></span>
            </div>
        </div>
    </div>
</div>

<style>
    .look-preview {
        position: relative;
        margin-bottom: 20px;
        overflow: hidden;
        border-radius: 10px;
        box-shadow: inset 0 0 0 0.5px var(--settings-hairline);
    }

    .look-preview-window {
        position: absolute;
        inset: 0;
        display: flex;
        padding: var(--window-inset);
        color: var(--fg);
        pointer-events: none;
    }

    .look-preview-window:global(.sidebar-right) {
        flex-direction: row-reverse;
    }

    .look-preview-banner {
        position: absolute;
        inset: 0;
        z-index: 0;
    }

    .look-preview-sidebar {
        position: relative;
        z-index: 1;
        display: flex;
        flex-direction: column;
        gap: calc(8px * var(--sidebar-spacing, 1));
        flex: none;
        width: 220px;
        padding: 6px var(--window-inset) 0 0;
        box-sizing: border-box;
    }

    .look-preview-window:global(.sidebar-right) .look-preview-sidebar {
        padding: 6px 0 0 var(--window-inset);
    }

    .look-preview-pins {
        display: grid;
        grid-template-columns: repeat(4, 1fr);
        gap: var(--pin-spacing, 8px);
    }

    .look-preview-nested {
        --row-depth: 1;
        --row-inset: 4px;
        --row-indent: 10px;
    }

    .look-preview-stage {
        position: relative;
        z-index: 1;
        display: flex;
        flex-direction: column;
        gap: var(--window-inset);
        flex: 1;
        min-width: 0;
    }

    .look-preview-page {
        display: grid;
        align-content: start;
        gap: 10px;
        flex: 1;
        padding: 18px;
        border-radius: var(--page-corner);
        background: var(--crest-paper);
        box-shadow: 0 1px 3px rgb(0 0 0 / 0.18);
    }

    .look-preview-line {
        width: 70%;
        height: 8px;
        border-radius: 4px;
        background: rgb(23 34 56 / 0.1);
    }

    .look-preview-line.wide {
        width: 90%;
        height: 14px;
    }

    .look-preview-line.short {
        width: 45%;
    }
</style>
