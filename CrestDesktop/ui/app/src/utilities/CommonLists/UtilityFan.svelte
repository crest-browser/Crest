<script lang="ts">
    import { untrack } from "svelte";

    import { Presence } from "../../animation/Presence";
    import { RovingFocus } from "../../shell/RovingFocus";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { UtilityPresentation } from "../UtilityPresentation.svelte";
    import NotificationBadge from "./NotificationBadge.svelte";
    import { UtilityFanModel } from "./UtilityFanModel.svelte";

    /**
     * The Mac's BrowserUtilityFanControl: Archive, History and Downloads
     * fanned out from the lists button onto the page beside the sidebar, with
     * the shown list highlighted in the Space's colour.
     */
    let {
        presentation,
    }: {
        /** The window's open list, which the fan shows and changes, and the button it comes out of. */
        presentation: UtilityPresentation;
    } = $props();

    const fan = new UtilityFanModel(untrack(() => presentation));
</script>

<div class="utility-fan" inert={!fan.isExpanded} aria-hidden={!fan.isExpanded} {@attach RovingFocus.toolbar.attach()}>
    {#each fan.surfaces as surface, index (surface.name)}
        <button
            class={["utility-fan-button", fan.isSelected(surface) && "selected"]}
            style:left="0px"
            style:top="0px"
            style:background={fan.backgroundStyle(surface)}
            style:transform={fan.transformStyle(index)}
            style:transition={fan.transitionCss(index)}
            title={surface.title}
            aria-label={surface.title}
            aria-pressed={fan.isSelected(surface)}
            {...{ "aria-description": fan.ariaDescriptionFor(surface) }}
            in:Presence.transition={fan.enterTransition(index)}
            out:Presence.transition={fan.exitTransition(index)}
            onclick={() => presentation.present(surface)}
        >
            <SymbolIcon name={fan.symbolFor(surface)} size={18} strokeWidth={fan.strokeWidthFor(surface)} />
            {#if fan.showsBadgeFor(surface)}
                <NotificationBadge
                    count={fan.badgeCount}
                    usesDangerTint={fan.badgeUsesDangerTint}
                    accent={fan.badgeColor}
                    tone={fan.badgeTone}
                    progress={fan.badgeProgress}
                />
            {/if}
        </button>
    {/each}
</div>
