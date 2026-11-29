<script lang="ts">
    import type { BrandColor, DownloadBadgeState, UtilitySurface } from "@crest/contracts";

    import SymbolIcon from "../../SymbolIcon.svelte";
    import { CommonListsButtonController } from "./CommonListsButtonController.svelte";
    import NotificationBadge from "./NotificationBadge.svelte";

    /**
     * The switcher's page-side accessory, matching the Mac's
     * BrowserSpaceSwitcherCommonListsButton: one control for Archive, History
     * and Downloads, wearing the symbol of the list it opens and badged while
     * downloads have finished unseen.
     */
    let {
        button = $bindable(null),
        expanded,
        chosen,
        badge,
        badgeColor,
        onToggle,
        onChoose,
    }: {
        /** The button while it is on screen, bound for the fan that comes out of it. */
        button?: HTMLButtonElement | null;
        expanded: boolean;
        chosen: UtilitySurface;
        badge: DownloadBadgeState | null;
        badgeColor: BrandColor;
        onToggle: () => void;
        onChoose: (surface: UtilitySurface) => void;
    } = $props();

    const controller = new CommonListsButtonController(
        () => expanded,
        () => chosen,
        () => badge,
        (surface) => onChoose(surface),
    );
</script>

<button
    bind:this={button}
    class={["chrome-button common-lists-button", expanded && "expanded"]}
    aria-label={controller.openedSurface.title}
    {...{ "aria-description": controller.ariaDescription }}
    aria-expanded={expanded}
    title={controller.tooltip}
    style:transform={controller.transformStyle}
    onclick={onToggle}
    onpointerdown={(event) => controller.handlePointerDown(event)}
    onkeydown={(event) => controller.handleKeyDown(event)}
    onkeyup={(event) => controller.handleKeyUp(event)}
    onblur={() => controller.handleBlur()}
    oncontextmenu={(event) => controller.handleContextMenu(event)}
>
    {#key controller.symbolKey}
        <span class="common-lists-symbol" {@attach (node) => controller.attachBounce(node)}>
            <SymbolIcon name={controller.openedSurface.symbol} size={16} strokeWidth={controller.symbolStrokeWidth} />
        </span>
    {/key}
    {#if controller.showsBadge}
        <NotificationBadge
            count={controller.badgeCount}
            usesDangerTint={controller.badgeUsesDangerTint}
            accent={badgeColor}
            progress={controller.badgeProgress}
        />
    {/if}
</button>
