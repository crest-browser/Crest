<script lang="ts">
    import type { TabState } from "@crest/contracts";

    import type { Session } from "../../boot";
    import { isGuide, useTabIconSource } from "./sidebar-parts.svelte";
    import TabIconFace from "./TabIconFace.svelte";

    /**
     * A pinned tile's icon and the ring the tile wears while its window shows
     * it, in the page's distinctive theme color or its icon's own color as the
     * core answers it, matching the Mac's `PinnedTabInteractionSurface`.
     */
    let { session, tab, pageId }: { session: Session; tab: TabState; pageId: string | null } = $props();

    // svelte-ignore state_referenced_locally
    const icon = useTabIconSource(
        session,
        () => tab,
        () => pageId,
    );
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
    guide={isGuide(tab)}
    size={19 * session.appearance.current.tabContentScale}
/>
