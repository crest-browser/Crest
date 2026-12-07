<script lang="ts">
    import { ChromeButtonPress } from "../../shell/ChromeButtonPress";
    import { TabIcon } from "../../shell/Sidebar";
    import type { ArchiveRowModel } from "../ArchiveRowModel";
    import LibraryTileLabel from "./LibraryTileLabel.svelte";

    /**
     * A page closed into the archive as a Library tile, as the Mac's
     * BrowserUtilityGridTile draws one: its icon large on the card and small
     * before its name, and why and when it was archived. It restores its tab.
     */
    let { model }: { model: ArchiveRowModel } = $props();
</script>

<button
    type="button"
    class="chrome-button library-tile"
    aria-label={model.row.accessibilityLabel}
    onclick={() => void model.restore()}
    {@attach ChromeButtonPress.surface}
>
    <LibraryTileLabel title={model.row.title} subtitle={model.row.tileSubtitle}>
        {#snippet picture()}
            <TabIcon session={model.session} tab={model.row.archivedTab.tab} pageId={null} size={32} />
        {/snippet}
        {#snippet badge()}
            <TabIcon session={model.session} tab={model.row.archivedTab.tab} pageId={null} />
        {/snippet}
    </LibraryTileLabel>
</button>
