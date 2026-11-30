import type { Spring } from "@crest/design";

// #region Types

export interface WheelPosition {
    readonly x: number;
    readonly y: number;
}

interface HandleSpring {
    readonly spring: Spring;
    readonly start: number;
    readonly offset: WheelPosition;
    readonly velocity: WheelPosition;
}

// #endregion

/** Positions one wheel handle, carrying its velocity over when a spring changes direction mid-flight. */
export class ColorWheelHandleTravel {
    // #region Static Variables

    private static readonly rest = { distance: 0.1, speed: 2 };

    // #endregion

    // #region Variables

    private readonly element: HTMLElement;
    private goal: WheelPosition | null;
    private run: HandleSpring | null;
    private frame: number;

    // #endregion

    // #region Constructors

    /** Moves the attached handle without altering the scale used for its entrance. */
    public constructor(element: HTMLElement) {
        this.element = element;
        this.goal = null;
        this.run = null;
        this.frame = 0;
    }

    // #endregion

    // #region Actions - Travel

    /** Changes the destination, springing only for movements that request it. */
    public follow(next: WheelPosition, timing: Spring | null, tick: FrameRequestCallback): void {
        if (this.goal && this.goal.x === next.x && this.goal.y === next.y) return;
        const from = this.goal;
        if (!from || !timing) {
            this.stop();
            this.goal = next;
            this.run = null;
            this.place(next);
            return;
        }
        const { offset, velocity } = this.sample(performance.now());
        this.stop();
        this.goal = next;
        this.run = {
            spring: timing,
            start: performance.now(),
            offset: { x: from.x + offset.x - next.x, y: from.y + offset.y - next.y },
            velocity,
        };
        this.frame = requestAnimationFrame(tick);
    }

    /** Draws the current spring position and asks for the next frame until it settles. */
    public advance(now: number, tick: FrameRequestCallback): void {
        if (!this.run || !this.goal) return;
        const { offset, velocity } = this.sample(now);
        const { distance, speed } = ColorWheelHandleTravel.rest;
        if (Math.hypot(offset.x, offset.y) < distance && Math.hypot(velocity.x, velocity.y) < speed) {
            this.run = null;
            this.place(this.goal);
            return;
        }
        this.place({ x: this.goal.x + offset.x, y: this.goal.y + offset.y });
        this.frame = requestAnimationFrame(tick);
    }

    /** Cancels a requested spring frame when the handle goes away. */
    public stop(): void {
        cancelAnimationFrame(this.frame);
    }

    private place(point: WheelPosition): void {
        this.element.style.translate = `${point.x}px ${point.y}px`;
    }

    private sample(now: number): { offset: WheelPosition; velocity: WheelPosition } {
        const run = this.run;
        if (!run) return { offset: { x: 0, y: 0 }, velocity: { x: 0, y: 0 } };
        const seconds = Math.max(now - run.start, 0) / 1000;
        const x = this.springAt(run.spring, run.offset.x, run.velocity.x, seconds);
        const y = this.springAt(run.spring, run.offset.y, run.velocity.y, seconds);
        return { offset: { x: x.offset, y: y.offset }, velocity: { x: x.velocity, y: y.velocity } };
    }

    /** Where SwiftUI's spring leaves the offset and velocity, here starting from anywhere at any speed. */
    private springAt(
        spring: Spring,
        offset: number,
        velocity: number,
        seconds: number,
    ): { offset: number; velocity: number } {
        const omega = (2 * Math.PI) / spring.visualDuration;
        const damping = Math.min(1, Math.max(0.01, 1 - spring.bounce));
        const decay = Math.exp(-damping * omega * seconds);
        if (damping >= 1) {
            const rate = velocity + omega * offset;
            return { offset: decay * (offset + rate * seconds), velocity: decay * (velocity - omega * seconds * rate) };
        }
        const ringing = omega * Math.sqrt(1 - damping * damping);
        const cos = Math.cos(ringing * seconds);
        const sin = Math.sin(ringing * seconds);
        return {
            offset: decay * (offset * cos + ((velocity + damping * omega * offset) / ringing) * sin),
            velocity:
                decay * (velocity * cos - ((damping * omega * velocity + omega * omega * offset) / ringing) * sin),
        };
    }

    // #endregion
}
