import { prefersReducedMotion } from "svelte/motion";

import type { TabStatusPresentation } from "./TabStatusPresentation.svelte";

// #region Types

/** The tab whose sound the bars follow, read as it stands now. */
export interface TabEqualizerSource {
    readonly status: TabStatusPresentation;
}

// #endregion

/**
 * Bars along the bottom of a tab while its page plays sound, as the Mac's
 * `BrowserTabEqualizerLayer`: one bar per band the engine measures, lowest on
 * the leading edge, side by side with no gap, easing to each new measure.
 * Without a measure the bars step through heights of their own. Reduce Motion
 * holds them at rest.
 */
export class TabEqualizerModel {
    // #region Static Variables

    /** The bars across the tab, one per band the engine measures. */
    public static readonly barCount = 24;

    /** The share of the tab's height a bar always keeps, and how much more it reaches at its peak. */
    private static readonly restingHeight = 0.12;
    private static readonly peakHeight = 0.6;

    private static readonly bars = Array.from({ length: TabEqualizerModel.barCount }, (_, index) => index);

    // #endregion

    // #region Variables

    private readonly source: TabEqualizerSource;

    /** The last measure, one level from 0 to 1 per bar, or null before the engine has measured. */
    private levels = $state.raw<readonly number[] | null>(null);

    /** Whether the bars step on their own, with no measure to follow. */
    public get stepsOnTheirOwn(): boolean {
        return this.levels === null && !prefersReducedMotion.current;
    }

    /** Each bar's height as a share of the tab's, in order. */
    public get heights(): readonly number[] {
        const levels = this.levels;
        return TabEqualizerModel.bars.map(
            (index) => TabEqualizerModel.restingHeight + TabEqualizerModel.peakHeight * (levels?.[index] ?? 0),
        );
    }

    public get color(): string {
        return this.source.status.barColor;
    }

    // #endregion

    // #region Constructors

    /** Follows the page's sound while the bars show and motion is allowed, during the component's initialization. */
    public constructor(source: TabEqualizerSource) {
        this.source = source;
        $effect(() => {
            if (prefersReducedMotion.current) return;
            return this.source.status.listen((bands) => this.measured(bands));
        });
    }

    // #endregion

    // #region Actions - Measuring

    /** Takes a new measure, sampling the engine's bands across the bars. */
    private measured(bands: Uint8Array): void {
        if (bands.length === 0) return;
        this.levels = TabEqualizerModel.bars.map(
            (index) => bands[Math.floor((index * bands.length) / TabEqualizerModel.barCount)] / 255,
        );
    }

    // #endregion
}
