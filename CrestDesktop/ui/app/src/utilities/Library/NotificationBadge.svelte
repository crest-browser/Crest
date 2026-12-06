<script lang="ts">
    import type { BrandColor, SpaceTextTone } from "@crest/contracts";
    import { motion as tokens } from "@crest/design";

    import { Presence } from "../../animation/Presence";
    import { BadgeAppearance } from "./BadgeAppearance";

    /**
     * BrowserUtilityNotificationBadge: the unseen count, up to 99, on a capsule
     * of the Space's accent, its count in the tone that reads over it, or of the
     * danger tint, optionally ringed with aggregate download progress.
     */
    let {
        count,
        usesDangerTint,
        accent,
        tone,
        progress,
    }: {
        count: number;
        usesDangerTint: boolean;
        accent: BrandColor;
        tone: SpaceTextTone;
        progress: number | null;
    } = $props();

    const appearance = $derived(new BadgeAppearance(usesDangerTint, accent, tone, progress));
    let width = $state(0);
    let height = $state(0);
    const ring = $derived(BadgeAppearance.ring(width, height));
</script>

<span
    class="utility-badge"
    aria-hidden="true"
    bind:clientWidth={width}
    bind:clientHeight={height}
    style:background={appearance.background}
    style:color={appearance.foreground}
    in:Presence.transition|global={{ pose: BadgeAppearance.hiddenPose, timing: tokens.floatingPane }}
    out:Presence.transition={{ pose: BadgeAppearance.hiddenPose, timing: tokens.floatingPane }}
>
    {count}{#if appearance.progressDash && ring}
        <!-- Drawn at the badge's own size, so the ring's corners stay concentric with the capsule's. -->
        <svg class="utility-badge-ring" viewBox="0 0 {width} {height}" stroke-width={BadgeAppearance.ringStroke}>
            <rect
                x={ring.inset}
                y={ring.inset}
                width={ring.width}
                height={ring.height}
                rx={ring.radius}
                ry={ring.radius}
                pathLength={100}
                stroke-dasharray={appearance.progressDash}
            />
        </svg>
    {/if}
</span>
