<script lang="ts">
    import type { BrandColor, DownloadBadgeState, UtilitySurface } from "@crest/contracts";

    import { presence } from "../../motion";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import NotificationBadge from "./NotificationBadge.svelte";
    import { UtilityFanController } from "./UtilityFanController.svelte";

    /**
     * The Mac's BrowserUtilityFanControl: Archive, History and Downloads
     * fanned out from the lists button onto the page beside the sidebar, with
     * the shown list highlighted in the Space's colour.
     */
    let {
        expanded,
        trigger,
        selected,
        badgeColor,
        badge,
        onSelect,
    }: {
        expanded: boolean;
        /** The lists button the fan comes out of. */
        trigger: HTMLButtonElement | null;
        selected: UtilitySurface | null;
        badgeColor: BrandColor;
        badge: DownloadBadgeState | null;
        onSelect: (surface: UtilitySurface) => void;
    } = $props();

    const controller = new UtilityFanController(
        () => expanded,
        () => trigger,
        () => selected,
        () => badgeColor,
        () => badge,
    );
</script>

<div class="utility-fan" aria-hidden={!expanded}>
    {#each controller.surfaces as surface, index (surface.name)}
        <button
            class={["utility-fan-button", controller.isSelected(surface) && "selected"]}
            style:left="0px"
            style:top="0px"
            style:background={controller.backgroundStyle(surface)}
            style:transform={controller.transformStyle(index)}
            style:transition={controller.transitionCss(index)}
            title={surface.title}
            aria-label={surface.title}
            aria-pressed={controller.isSelected(surface)}
            {...{ "aria-description": controller.ariaDescriptionFor(surface) }}
            in:presence={controller.enterTransition(index)}
            out:presence={controller.exitTransition(index)}
            onclick={() => onSelect(surface)}
        >
            <SymbolIcon
                name={controller.symbolFor(surface)}
                size={18}
                strokeWidth={controller.strokeWidthFor(surface)}
            />
            {#if controller.showsBadgeFor(surface)}
                <NotificationBadge
                    count={controller.badgeCount}
                    usesDangerTint={controller.badgeUsesDangerTint}
                    accent={badgeColor}
                    progress={controller.badgeProgress}
                />
            {/if}
        </button>
    {/each}
</div>
