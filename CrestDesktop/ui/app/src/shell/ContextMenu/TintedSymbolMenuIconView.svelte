<script lang="ts">
    import type { TintedSymbolMenuIcon } from "@crest/contracts";
    import { glyphs } from "@crest/design";

    import { BrandColorStyle } from "../../appearance/BrandColorStyle";
    import { EmojiIcon } from "../../appearance/EmojiIcon";
    import SymbolIcon from "../../SymbolIcon.svelte";

    /** A folder or group menu row's artwork, as the Mac's BrowserFolderArtwork and BrowserFolderMenuIcon. */
    let { icon }: { icon: TintedSymbolMenuIcon } = $props();

    const tint = $derived(BrandColorStyle.css(icon.tint));
    const emoji = $derived(EmojiIcon.emojiOf(icon.symbol));
</script>

<span class="context-menu-tinted" style:color={tint}>
    {#if emoji}
        <span style:font-size="{glyphs.menu.size}px">{emoji}</span>
    {:else}
        <SymbolIcon name={icon.symbol} role={glyphs.menu}>
            {#snippet fallback()}
                <SymbolIcon name="folder.fill" role={glyphs.menu} />
            {/snippet}
        </SymbolIcon>
    {/if}
</span>
