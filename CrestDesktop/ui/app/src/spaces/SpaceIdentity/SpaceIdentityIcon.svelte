<script lang="ts">
    import { type SpaceBranding, SpaceIconStyleKinds, SpaceWell } from "@crest/contracts";

    import { css, emojiOf } from "../../branding";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { DraftFills } from "../DraftFills";
    import type { LookFills } from "../space-fills";
    import SpaceCrestIcon from "./SpaceCrestIcon.svelte";

    /**
     * BrowserSpaceIdentityIcon: the crest, or the symbol at 56% of the icon in
     * the middle of the Accent, or the emoji at 68%, in the colors the core
     * draws the Space in (`paint`); the Space editor gives only its draft look.
     */
    let {
        symbol,
        branding,
        paint,
        size,
    }: { symbol: string; branding: SpaceBranding; paint?: LookFills; size: number } = $props();

    const emoji = $derived(emojiOf(symbol));
    const accent = $derived((paint ?? new DraftFills(branding)).wells[SpaceWell.accent.slot]);
</script>

{#if branding.iconStyle.kind === SpaceIconStyleKinds.LayeredCrest}
    <SpaceCrestIcon {branding} {paint} {size} />
{:else if emoji}
    <span class="space-identity-emoji" style:width="{size}px" style:height="{size}px" style:font-size="{size * 0.68}px">
        {emoji}
    </span>
{:else}
    <span class="space-identity-symbol" style:width="{size}px" style:height="{size}px" style:color={css(accent.middle)}>
        <SymbolIcon name={symbol} size={size * 0.56} strokeWidth={2.25} />
    </span>
{/if}
