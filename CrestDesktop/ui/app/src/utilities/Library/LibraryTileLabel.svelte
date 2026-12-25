<script lang="ts">
    import type { Snippet } from "svelte";

    import "./library.css";

    /**
     * What a Library tile shows, as the Mac's BrowserUtilityGridTileLabel: a
     * picture of the page or file on a card, then its name, led by the page's
     * icon where it has one, and a line under it.
     */
    let { title, subtitle, picture, badge }: { title: string; subtitle: string; picture: Snippet; badge?: Snippet } =
        $props();
</script>

<span class="library-tile-card">{@render picture()}</span>
<span class="library-tile-title">
    {#if badge}<span class="library-tile-badge">{@render badge()}</span>{/if}
    <span class="library-tile-name">{title}</span>
</span>
<span class="library-tile-subtitle">{subtitle}</span>
