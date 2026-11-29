<script lang="ts">
    import type { BrandColor } from "@crest/contracts";
    import { motion as tokens } from "@crest/design";

    import { presence } from "../../motion";
    import { BadgeAppearance } from "./BadgeAppearance";

    /**
     * BrowserUtilityNotificationBadge: the unseen count, up to 99, on a capsule
     * of the Space's accent or danger tint, optionally ringed with aggregate
     * download progress.
     */
    let {
        count,
        usesDangerTint,
        accent,
        progress,
    }: {
        count: number;
        usesDangerTint: boolean;
        accent: BrandColor;
        progress: number | null;
    } = $props();

    const appearance = $derived(new BadgeAppearance(usesDangerTint, accent, progress));
</script>

<span
    class="utility-badge"
    aria-hidden="true"
    style:background={appearance.background}
    style:color={appearance.foreground}
    in:presence|global={{ pose: BadgeAppearance.hiddenPose, timing: tokens.floatingPane }}
    out:presence={{ pose: BadgeAppearance.hiddenPose, timing: tokens.floatingPane }}
>
    {count}{#if appearance.progressDash}
        <svg class="utility-badge-ring" viewBox="0 0 100 100" preserveAspectRatio="none">
            <rect
                x="0.75"
                y="0.75"
                width="98.5"
                height="98.5"
                rx="49"
                ry="49"
                pathLength={100}
                stroke-dasharray={appearance.progressDash}
            />
        </svg>
    {/if}
</span>
