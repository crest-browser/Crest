<script lang="ts">
    import { type ArchiveUtilityRow, DesignGlyph, type HistoryUtilityRow, UtilitySurface } from "@crest/contracts";

    import type { Session } from "../../Session";
    import { ChromeButtonPress } from "../../shell/ChromeButtonPress";
    import { TabIcon } from "../../shell/Sidebar";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { UtilityListModel } from "../UtilityListModel.svelte";
    import LibraryBadge from "./LibraryBadge.svelte";
    import LibraryTileLabel from "./LibraryTileLabel.svelte";

    /** BrowserUtilityListRow and BrowserUtilityGridTile share the same page and action. */
    let {
        row,
        list,
        session,
        tile,
    }: {
        row: ArchiveUtilityRow | HistoryUtilityRow;
        list: UtilityListModel;
        session: Session;
        tile: boolean;
    } = $props();

    const archive = $derived("archivedTab" in row ? row : null);
    const tone = $derived(archive?.subtitleTone);
</script>

{#snippet icon(size: number)}
    {#if archive}
        <TabIcon {session} tab={archive.archivedTab.tab} pageId={null} {size} />
    {:else}
        <SymbolIcon name="globe" {size} />
    {/if}
{/snippet}

{#snippet mark(size: number)}
    <span class="library-mark" class:utility-row-icon={!tile}>
        {@render icon(size)}
        <LibraryBadge
            surface={archive ? UtilitySurface.archive : UtilitySurface.history}
            paired={archive?.hasHistory ?? false}
        />
    </span>
{/snippet}

<button
    type="button"
    class={tile ? "chrome-button library-tile" : "utility-row"}
    aria-label={row.accessibilityLabel}
    oncontextmenu={(event) => list.pageMenu(event, row)}
    onclick={() => list.openPage(row)}
    {@attach tile ? ChromeButtonPress.surface : undefined}
>
    {#if tile}
        <LibraryTileLabel title={row.title} subtitle={row.tileSubtitle}>
            {#snippet picture()}{@render mark(DesignGlyph.libraryTile.size)}{/snippet}
            {#snippet badge()}{@render icon(DesignGlyph.libraryRow.size)}{/snippet}
        </LibraryTileLabel>
    {:else}
        {@render mark(DesignGlyph.libraryRow.size)}
        <span class="utility-row-text">
            <span class="utility-row-title">{row.title}</span>
            <span
                class="utility-row-subtitle"
                style:color={tone ? `var(--status-${tone.name}, var(--fg-secondary))` : undefined}
            >
                {#if archive}<SymbolIcon
                        name={archive.subtitleSymbol}
                        size={9}
                        strokeWidth={2.5}
                    />{` ${row.subtitle}`}{:else}{row.subtitle}{/if}
            </span>
        </span>
        <span class="utility-row-trailing" class:tertiary={!archive}>
            <SymbolIcon name={row.trailingSymbol} size={DesignGlyph.row.size} />
        </span>
    {/if}
</button>
