import { getContext, setContext } from "svelte";
import { SvelteMap } from "svelte/reactivity";

import {
    EnginePresentationResponder,
    type PageContentPainted,
    type PageLoadingChanged,
    type PageLoadProgressed,
    type PageNavigationCommitted,
    type PageNavigationFailed,
    type PageNavigationStarted,
    type PageRendererGone,
    type PageState,
    type PageViewClosed,
    type PageViewUnavailable,
} from "@crest/contracts";

// #region Types

interface PageLoad {
    readonly active: boolean;
    readonly progress: number;
}

// #endregion

/** The page's determinate address fill and first-paint readiness, as on BrowserWebPageSurface. */
export class PageAddressLoads extends EnginePresentationResponder {
    // #region Static Variables

    private static readonly context = Symbol();
    private static readonly minimumFill = 0.04;
    // WebContents can publish its initial sample just before it announces the navigation.
    private static readonly initialEngineProgress = 0.1;

    // #endregion

    // #region Variables

    private readonly loads = new SvelteMap<string, PageLoad>();
    private readonly starting = new Set<string>();
    private readonly painted = new SvelteMap<string, boolean>();

    // #endregion

    // #region Constructors

    public constructor() {
        super();
        setContext(PageAddressLoads.context, this);
    }

    // #endregion

    // #region Actions - Presentation

    public static withinWindow(): PageAddressLoads | undefined {
        return getContext(PageAddressLoads.context);
    }

    /** The Mac fills at least the leading edge while a navigation is in progress. */
    public fill(page: PageState): number {
        const load = this.loads.get(page.id);
        const loading = load?.active ?? page.live.isLoading;
        return loading ? Math.max(PageAddressLoads.minimumFill, load?.progress ?? 0) : 0;
    }

    /** A new embed waits for first paint or load end, and a resident page stays revealed. */
    public reveals(page: PageState): boolean {
        const load = this.loads.get(page.id);
        return !(load?.active ?? page.live.isLoading) || (this.painted.get(page.id) === true && !!page.live.url);
    }

    // #endregion

    // #region Actions - Reports

    public override pageNavigationStarted(report: PageNavigationStarted): void {
        const progress = this.starting.delete(report.pageId) ? PageAddressLoads.initialEngineProgress : 0;
        this.loads.set(report.pageId, { active: true, progress });
    }

    public override pageLoadingChanged(report: PageLoadingChanged): void {
        this.setLoading(report.pageId, report.isLoading);
    }

    public override pageNavigationCommitted(report: PageNavigationCommitted): void {
        this.setLoading(report.pageId, report.isLoading);
    }

    public override pageLoadProgressed(report: PageLoadProgressed): void {
        const load = this.loads.get(report.pageId);
        // The engine orders reports with starts and stops per WebContents. Its
        // progress notification carries no navigation ID of its own.
        if (report.progress === PageAddressLoads.initialEngineProgress) {
            this.starting.add(report.pageId);
        } else {
            this.starting.delete(report.pageId);
        }
        if (!load?.active || !Number.isFinite(report.progress) || report.progress <= load.progress) return;
        this.loads.set(report.pageId, { active: true, progress: Math.min(1, report.progress) });
    }

    public override pageNavigationFailed(report: PageNavigationFailed): void {
        this.setLoading(report.pageId, false);
    }

    public override pageContentPainted(report: PageContentPainted): void {
        this.painted.set(report.pageId, true);
    }

    public override pageRendererGone(report: PageRendererGone): void {
        this.forget(report.pageId);
    }

    public override pageViewClosed(report: PageViewClosed): void {
        this.forget(report.pageId);
    }

    public override pageViewUnavailable(report: PageViewUnavailable): void {
        this.forget(report.pageId);
    }

    private setLoading(pageId: string, loading: boolean): void {
        if (loading && this.loads.get(pageId)?.active) return;
        const initial = this.starting.delete(pageId);
        const progress = loading && initial ? PageAddressLoads.initialEngineProgress : 0;
        this.loads.set(pageId, { active: loading, progress });
    }

    private forget(pageId: string): void {
        this.starting.delete(pageId);
        this.painted.delete(pageId);
        this.loads.delete(pageId);
    }

    // #endregion
}
