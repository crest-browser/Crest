<script lang="ts">
    import type { LibraryCornerState } from "./LibraryCornerState.svelte";
    import LibraryFlyout from "./LibraryFlyout.svelte";
    import LibraryPile from "./LibraryPile.svelte";
    import NotificationBadge from "./NotificationBadge.svelte";
    import "./library.css";

    /**
     * What the Library button's corner lays over the sidebar, as the Mac's
     * BrowserSidebarLibraryCornerLayer: the list of downloads that grows up
     * out of it while the pointer rests there (LibraryFlyout), and above it
     * the pile of new files (LibraryPile), which moves between the button and
     * the list's rows, with the badge on top. The badge counts only the new
     * downloads the pile does not show and rings with the progress of those
     * on their way; it tucks away under the files as they rise over it into
     * the list, and comes back once they have settled. Only the list takes
     * the pointer; the button under the pile takes its clicks.
     */
    let { corner }: { corner: LibraryCornerState } = $props();
</script>

<div class="library-corner-layer" {@attach (node) => corner.attachLayer(node)}>
    {#if corner.flyout.isShown && corner.rows.length > 0}
        <LibraryFlyout {corner} />
    {/if}
    <LibraryPile {corner} />
    {#if corner.corner}
        {@const frame = corner.corner}
        <div
            class={["library-corner-badge", corner.badgeCovered && "covered"]}
            style:left="{frame.x}px"
            style:top="{frame.y}px"
            style:width="{frame.width}px"
            style:height="{frame.height}px"
            style:transition={corner.badgeTransition}
        >
            {#if corner.showsBadge}
                {@const appearance = corner.badgeAppearance}
                <NotificationBadge
                    count={corner.badgeCount}
                    background={appearance.background}
                    foreground={appearance.foreground}
                    progress={corner.badgeProgress}
                    transferring={corner.badgeTransferring}
                />
            {/if}
        </div>
    {/if}
</div>
