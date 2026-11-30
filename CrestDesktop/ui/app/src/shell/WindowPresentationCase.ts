import type {
    ContentMessagePosted,
    EnginePresentation,
    PageCaptured,
    PageNavigationCommitted,
    PeekRequested,
} from "@crest/contracts";

import type { WindowEngineReports } from "./WindowEngineReports.svelte";

/** A report whose additional presentation belongs to a window's pages or Peek. */
export class WindowPresentationCase<Report extends EnginePresentation> {
    // #region Static Variables

    /** A navigation that can make the Peek's page ready. */
    private static readonly committed = new WindowPresentationCase<PageNavigationCommitted>(
        "PageNavigationCommitted",
        (report, window) => window.navigationCommitted(report),
    );

    /** A page's isolated script reporting back to its window. */
    private static readonly contentMessage = new WindowPresentationCase<ContentMessagePosted>(
        "ContentMessagePosted",
        (report, window) => window.contentMessagePosted(report),
    );

    /** A page asking the window to open a Peek. */
    private static readonly peek = new WindowPresentationCase<PeekRequested>("PeekRequested", (report, window) =>
        window.peekRequested(report),
    );

    /** A still received for the switcher or the Space pager. */
    private static readonly captured = new WindowPresentationCase<PageCaptured>("PageCaptured", (report, window) =>
        window.pageCaptured(report),
    );

    /** Reports with window-specific actions. Other reports still reach the shared sinks. */
    public static readonly all = [
        WindowPresentationCase.committed,
        WindowPresentationCase.contentMessage,
        WindowPresentationCase.peek,
        WindowPresentationCase.captured,
    ] as const;

    // #endregion

    // #region Variables

    /** The report's name in the generated contract. */
    private readonly name: Report["$kind"];

    /** The action on the window receiving this report. */
    private readonly receive: (report: Report, window: WindowEngineReports) => void;

    // #endregion

    // #region Constructors

    /** Binds a report's generated name to the action for its exact report type. */
    private constructor(name: Report["$kind"], receive: (report: Report, window: WindowEngineReports) => void) {
        this.name = name;
        this.receive = receive;
    }

    // #endregion

    // #region Actions - Dispatch

    /** Selects the case that owns a report, if it has a window-specific action. */
    public static named(name: EnginePresentation["$kind"]): (typeof WindowPresentationCase.all)[number] | undefined {
        for (const candidate of WindowPresentationCase.all) {
            if (candidate.name === name) return candidate;
        }
        return undefined;
    }

    /** Delivers a report to the case selected by its generated discriminant. */
    public static present(report: EnginePresentation, window: WindowEngineReports): void {
        WindowPresentationCase.named(report.$kind)?.apply(report, window);
    }

    /** Calls the receiver for the type already selected at the boundary. */
    private apply(report: EnginePresentation, window: WindowEngineReports): void {
        this.receive(report as Report, window);
    }

    // #endregion
}
