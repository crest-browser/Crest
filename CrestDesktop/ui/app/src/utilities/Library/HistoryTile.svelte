<script lang="ts">
    import { ChromeButtonPress } from "../../shell/ChromeButtonPress";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { HistoryRowModel } from "../HistoryRowModel";
    import LibraryTileLabel from "./LibraryTileLabel.svelte";

    /**
     * A visit as a Library tile, as the Mac's BrowserUtilityGridTile draws one:
     * the site's mark large on the card and small before its name, and its
     * site and when it was visited. It opens the visit, and a right-click
     * opens its menu.
     */
    let { model }: { model: HistoryRowModel } = $props();
</script>

<button
    type="button"
    class="chrome-button library-tile"
    aria-label={model.row.accessibilityLabel}
    onclick={() => model.open()}
    oncontextmenu={(event) => model.openContextMenu(event)}
    {@attach ChromeButtonPress.surface}
>
    <LibraryTileLabel title={model.row.title} subtitle={model.row.tileSubtitle}>
        {#snippet picture()}
            <SymbolIcon name="globe" size={32} />
        {/snippet}
        {#snippet badge()}
            <SymbolIcon name="globe" size={16} />
        {/snippet}
    </LibraryTileLabel>
</button>
