<script lang="ts">
    import crestIcon from "../../../../../../CrestShared/Resources/AppIconPreviews.xcassets/CrestPreview.imageset/icon.png";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { TabIconFaceModel } from "./TabIconFaceModel.svelte";

    /**
     * A tab's icon, or its symbol while it has none. A site without an icon of
     * its own wears the engine's grey globe, as the Mac's tabs do.
     */
    let {
        icon,
        symbol,
        guide = false,
        size,
    }: { icon: string | null; symbol: string; guide?: boolean; size: number } = $props();

    const model = new TabIconFaceModel({
        get icon() {
            return icon;
        },
        get symbol() {
            return symbol;
        },
        get guide() {
            return guide;
        },
    });
</script>

{#if model.emoji}
    <span
        class="tab-icon tab-emoji"
        style:width="{size}px"
        style:height="{size}px"
        style:font-size="{size * 0.85}px"
        aria-hidden="true"
    >
        {model.emoji}
    </span>
{/if}
{#if model.showsGuide}
    <img class="tab-icon" src={crestIcon} width={size} height={size} alt="" />
{/if}
{#if model.faviconUrl}
    <img class="tab-icon" src={model.faviconUrl} width={size} height={size} alt="" onerror={() => model.markFailed()} />
{/if}
{#if model.showsSymbol}
    <SymbolIcon name={symbol} {size} class={model.symbolClass} />
{/if}
