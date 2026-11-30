import { untrack } from "svelte";
import { Tween } from "svelte/motion";

import { Timed } from "../animation/Timed";

interface FlightPoint {
    readonly x: number;
    readonly y: number;
}

/** Where a file flies: from the shown card to the lists button, kept below `top`. */
export interface FlightPath {
    readonly from: FlightPoint;
    readonly to: FlightPoint;
    readonly top: number;
}

/** Notifies the flight layer once the flying file reaches its destination. */
export interface FlyingFileHost {
    landed(): void;
}

/**
 * Drives `BrowserMacDownloadFlightIcon`: the file fades in over a beat, flies
 * along a quadratic arc lifted above both ends by a third of the distance (up
 * to 140px), shrinks to a third, and fades out over the last tenth of its arc.
 */
export class FlyingFileModel {
    // #region Static Variables

    private static readonly appearing = Timed.of({ duration: 0.14, ease: "easeOut" });
    private static readonly flying = Timed.of({ duration: 0.78, ease: "easeInOut", delay: 0.1 });
    private static readonly maximumLift = 140;
    private static readonly liftShare = 0.3;
    private static readonly topMargin = 20;
    private static readonly offsetX = 21;
    private static readonly offsetY = 23;

    // #endregion

    // #region Variables

    private readonly path: FlightPath;
    private readonly host: FlyingFileHost;
    private readonly appearance: Tween<number>;
    private readonly progress: Tween<number>;
    private readonly controlX: number;
    private readonly controlY: number;

    /** The current CSS transform positioning and scaling the flying file icon. */
    public get transform(): string {
        const t = this.progress.current;
        const x = FlyingFileModel.along(t, this.path.from.x, this.controlX, this.path.to.x) - FlyingFileModel.offsetX;
        const y = FlyingFileModel.along(t, this.path.from.y, this.controlY, this.path.to.y) - FlyingFileModel.offsetY;
        const scale = (1 - t * 0.68) * (0.55 + 0.45 * this.appearance.current);
        return `translateX(${x}px) translateY(${y}px) scale(${scale})`;
    }

    /** The current opacity, rising on appearance and fading over the final tenth of flight. */
    public get opacity(): number {
        const t = this.progress.current;
        return this.appearance.current * (1 - Math.min(Math.max((t - 0.9) / 0.1, 0), 1));
    }

    // #endregion

    // #region Constructors

    /** Starts the single-shot appearance and arc flight along `path`. */
    public constructor(path: FlightPath, host: FlyingFileHost) {
        this.path = path;
        this.host = host;
        this.appearance = new Tween(0);
        this.progress = new Tween(0);

        const lift = Math.min(
            FlyingFileModel.maximumLift,
            Math.hypot(path.to.x - path.from.x, path.to.y - path.from.y) * FlyingFileModel.liftShare,
        );
        this.controlX = (path.from.x + path.to.x) / 2;
        this.controlY = Math.max(path.top + FlyingFileModel.topMargin, Math.min(path.from.y, path.to.y) - lift);

        $effect(() => this.runFlight());
    }

    // #endregion

    // #region Actions - Flight

    private runFlight(): () => void {
        let stopped = false;
        const run = async (): Promise<void> => {
            await this.appearance.set(1, {
                duration: FlyingFileModel.appearing.duration,
                easing: FlyingFileModel.appearing.easing,
            });
            if (stopped) return;
            await this.progress.set(1, {
                duration: FlyingFileModel.flying.duration,
                easing: FlyingFileModel.flying.easing,
                delay: FlyingFileModel.flying.delay,
            });
            if (!stopped) this.host.landed();
        };
        untrack(() => void run());
        return () => {
            stopped = true;
        };
    }

    private static along(t: number, start: number, control: number, end: number): number {
        const remaining = 1 - t;
        return remaining * remaining * start + 2 * remaining * t * control + t * t * end;
    }

    // #endregion
}
