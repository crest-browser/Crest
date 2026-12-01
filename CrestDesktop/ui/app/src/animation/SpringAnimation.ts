import { type Spring, type SpringCurve, SpringMotion } from "@crest/design";

import { Timed } from "./Timed";

// #region Types

interface SpringPresentation {
    readonly pose: readonly number[];
    readonly velocity: readonly number[];
}

// #endregion

/** A compositor spring that can hand a replacement its current pose and velocity. */
export class SpringAnimation {
    // #region Static Variables

    private static readonly sampleMilliseconds = 4;

    // #endregion

    // #region Variables

    private readonly element: Element;
    private animation: Animation | null = null;
    private frames: readonly (readonly number[])[] = [];
    private curves: readonly SpringCurve[] = [];
    private step = 0;
    private destination: readonly number[] | null = null;

    // #endregion

    // #region Constructors

    public constructor(element: Element) {
        this.element = element;
    }

    // #endregion

    // #region Actions - Playback

    /** Samples the same linear segments that the compositor interpolates. */
    public sample(): SpringPresentation | null {
        const animation = this.animation;
        if (!animation) return null;
        const time = Math.max(0, Number(animation.currentTime ?? 0));
        const frame = time / this.step;
        if (frame >= this.frames.length - 1) return null;
        const index = Math.min(Math.floor(frame), this.frames.length - 2);
        const from = this.frames[index];
        const to = this.frames[index + 1];
        return {
            pose: from.map((value, channel) => value + (to[channel] - value) * (frame - index)),
            velocity: this.curves.map((curve) => curve.velocity(time / 1000)),
        };
    }

    /** Cancels playback after the caller has sampled any pose it needs. */
    public cancel(): void {
        this.animation?.cancel();
        this.animation = null;
    }

    /** Retargets persistent compositor properties from their current position and velocity. */
    public follow(
        timing: Spring | null,
        to: readonly number[],
        keyframe: (pose: readonly number[]) => Keyframe,
        settle: (pose: readonly number[]) => void,
        finished?: () => void,
    ): void {
        const destination = this.destination;
        if (timing && destination?.every((value, index) => value === to[index])) return;
        const current = this.sample();
        this.destination = to;
        settle(to);
        if (!timing || !destination) {
            this.cancel();
            finished?.();
            return;
        }
        this.play(timing, current?.pose ?? destination, to, keyframe, current?.velocity, finished);
    }

    public play(
        timing: Spring,
        from: readonly number[],
        to: readonly number[],
        keyframe: (pose: readonly number[]) => Keyframe,
        velocity: readonly number[] = [],
        finished?: () => void,
    ): void {
        this.cancel();
        if (from.every((value, index) => value === to[index] && !velocity[index])) {
            finished?.();
            return;
        }
        const curves = to.map((value, index) => SpringMotion.travel(timing, value - from[index], velocity[index] ?? 0));
        const duration = Math.max(...curves.map((curve) => curve.duration));
        if (Timed.reducesMotion() || !duration) {
            finished?.();
            return;
        }
        const steps = Math.ceil(duration / SpringAnimation.sampleMilliseconds);
        this.step = duration / steps;
        this.curves = curves;
        this.frames = Array.from({ length: steps + 1 }, (_, index) =>
            index === steps
                ? to
                : from.map((value, channel) => value + curves[channel].position((index * this.step) / 1000)),
        );
        const keyframes = this.frames.map(keyframe);
        const animation = this.element.animate(keyframes, { duration, fill: "backwards" });
        this.animation = animation;
        animation.onfinish = () => {
            if (this.animation !== animation) return;
            this.animation = null;
            finished?.();
        };
    }

    // #endregion
}
