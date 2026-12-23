import { Tween } from "svelte/motion";

import { motion } from "@crest/design";

import { Timed } from "../../animation/Timed";

/** The turn and Stop transition follow BrowserReloadFeedbackIcon on the Mac. */
export class PageReloadModel {
    // #region Static Variables

    // RotateCw starts with its tip 66 degrees clockwise from twelve o'clock.
    private static readonly fadeStart = 315 - 66 - 60;
    private static readonly remaining = 360 - PageReloadModel.fadeStart;

    // #endregion

    // #region Variables

    private readonly source: { readonly isLoading: boolean; reloadOrStop(): void };
    private readonly loading = $derived.by(() => this.source.isLoading);
    private readonly turn = new Tween(360);
    private readonly beforeFade = $derived(this.turn.current < PageReloadModel.fadeStart);
    private readonly stop = new Tween(0);
    private ready = $state(false);
    private followsTurn = $state(false);
    private readonly visible = $derived(
        this.ready && (this.followsTurn ? !this.beforeFade : this.turn.current === 360),
    );

    // Rotate through the upper-left tip of the X during the 75-degree fade.
    public readonly progress = $derived(
        this.followsTurn
            ? Math.min(
                  this.stop.current,
                  Math.max(0, (this.turn.current - PageReloadModel.fadeStart) / PageReloadModel.remaining),
              )
            : this.stop.current,
    );
    public readonly rotation = $derived(
        this.turn.current - (this.followsTurn ? (PageReloadModel.remaining - 75) * this.progress : 0),
    );
    public readonly stopScale = new Tween(motion.stopEntranceScale);
    public readonly stopOpacity = new Tween(0);

    // #endregion

    // #region Constructors

    public constructor(source: { readonly isLoading: boolean; reloadOrStop(): void }) {
        this.source = source;
        $effect(() => {
            if (!this.loading) {
                this.ready = false;
                return;
            }
            const timeout = setTimeout(() => {
                // Sample once. A late load must not pull the arrow backwards.
                this.followsTurn = this.beforeFade;
                this.ready = true;
            }, motion.stopSymbolDelay);
            return () => clearTimeout(timeout);
        });
        $effect(() => {
            const reduced = Timed.reducesMotion();
            if (reduced) void this.turn.set(360, { duration: 0 });
            const timing = Timed.of(motion.controlState);
            void this.stop.set(this.followsTurn ? Number(this.ready) : Number(this.visible), {
                duration: reduced || this.beforeFade ? 0 : timing.duration,
                easing: timing.easing,
            });
        });
        $effect(() => {
            const visible = this.visible;
            const reduced = Timed.reducesMotion();
            const fade = Timed.of(visible ? motion.surface : motion.controlState);
            const settle = Timed.of(visible ? motion.stopSettle : motion.controlState);
            void this.stopOpacity.set(visible ? 1 : 0, {
                duration: reduced ? 0 : fade.duration,
                easing: fade.easing,
            });
            void this.stopScale.set(visible ? 1 : motion.stopEntranceScale, {
                duration: reduced ? 0 : settle.duration,
                easing: settle.easing,
            });
        });
    }

    // #endregion

    // #region Actions - Reload

    public activate(): void {
        if (!this.loading && !Timed.reducesMotion() && this.turn.current === 360 && this.stop.current === 0) {
            const timing = Timed.of(motion.reloadTurn);
            this.followsTurn = false;
            void this.turn.set(0, { duration: 0 });
            void this.turn.set(360, { duration: timing.duration, easing: timing.easing });
        }
        this.source.reloadOrStop();
    }

    // #endregion
}
