<script lang="ts">
    import { motion as tokens } from "@crest/design";

    import { Presence } from "../../animation/Presence";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { BadgeAppearance } from "./BadgeAppearance";

    /**
     * BrowserUtilityNotificationBadge: a count of new things, up to 99, on a
     * capsule of the badge's colour, its count in the ink that reads over it,
     * or the arrow of a download on its way where there is nothing new to
     * count. While downloads run it wears their progress as a ring round
     * itself (BrowserDownloadProgressRing): an arc that fills while their size
     * is known, and a quarter arc going round once a second while it is not,
     * which holds still where motion is reduced. The ring fades in and out.
     */
    let {
        count,
        background,
        foreground,
        progress,
        transferring,
    }: {
        /** How many new things it counts; none shows the arrow. */
        count: number;
        background: string;
        foreground: string;
        /** The running downloads' finished fraction, or null while it cannot be known or none runs. */
        progress: number | null;
        /** Whether downloads are running, which rings the badge even while their size cannot be known. */
        transferring: boolean;
    } = $props();

    let width = $state(0);
    let height = $state(0);
    const ring = $derived(transferring || progress !== null ? BadgeAppearance.ring(width, height) : null);
</script>

<span
    class="utility-badge"
    aria-hidden="true"
    bind:clientWidth={width}
    bind:clientHeight={height}
    style:background
    style:color={foreground}
    in:Presence.transition|global={{ pose: BadgeAppearance.hiddenPose, timing: tokens.floatingPane }}
    out:Presence.transition={{ pose: BadgeAppearance.hiddenPose, timing: tokens.floatingPane }}
>
    {#if count > 0}
        {Math.min(count, 99)}
    {:else}
        <SymbolIcon name="arrow.down" size={9} strokeWidth={2.75} />
    {/if}
    {#if ring}
        <!-- Round the badge, outside the frame it is placed by. -->
        <svg
            class="utility-badge-ring"
            width={ring.width}
            height={ring.height}
            viewBox="0 0 {ring.width} {ring.height}"
            style:inset="-{ring.overhang}px"
            stroke-width={BadgeAppearance.ringStroke}
            transition:Presence.transition={{ pose: { opacity: 0 }, timing: tokens.contentState }}
        >
            <path class="utility-badge-track" d={ring.outline} />
            {#if progress !== null}
                <path
                    class="utility-badge-arc"
                    d={ring.outline}
                    pathLength="100"
                    style:stroke={background}
                    stroke-dasharray="{BadgeAppearance.arc(progress)} 100"
                />
            {:else}
                <path class="utility-badge-arc turning" d={ring.outline} pathLength="100" style:stroke={background} />
            {/if}
        </svg>
    {/if}
</span>
