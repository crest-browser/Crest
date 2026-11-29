<script lang="ts">
    import { untrack } from "svelte";

    import { type TabIconInput, TabIconPresentation } from "../../TabIconPresentation.svelte";
    import TabIconFace from "./TabIconFace.svelte";

    /**
     * A pinned tile's icon and the ring the tile wears while its window shows
     * it, in the page's distinctive theme color or its icon's own color as the
     * core answers it, matching the Mac's `PinnedTabInteractionSurface`.
     */
    let props: TabIconInput = $props();
    const icon = new TabIconPresentation(untrack(() => props));
    const session = $derived(props.session);
    const tab = $derived(props.tab);
    const ring = $derived(
        session.appearance.current.tabs.usesWebsitePinColor
            ? (session.faviconColors.ringFor(tab.id, icon.current, tab.iconAccent) ?? "var(--chrome-accent)")
            : "var(--chrome-accent)",
    );
</script>

<span class="pin-ring" style:--pin-accent={ring} aria-hidden="true"></span>
<TabIconFace
    icon={icon.current}
    symbol={tab.symbol}
    guide={icon.isGuide}
    size={19 * session.appearance.current.tabContentScale}
/>
