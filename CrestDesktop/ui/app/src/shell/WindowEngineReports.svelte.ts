import { untrack } from "svelte";

import {
    type ContentMessagePosted,
    EnginePresentationResponder,
    type PageCaptured,
    type PageNavigationCommitted,
    type PeekRequested,
    readEnginePresentation,
    WireReader,
} from "@crest/contracts";

import type { Session } from "../boot";
import { extensions } from "../extensions";
import { pageStills } from "../spaces/PageStills";
import type { TabPictures } from "../switcher/tab-pictures";
import { coreState } from "../use-core";
import { blockedPopups } from "./BlockedPopups";
import { PeekPaintMessage } from "./PeekPaintMessage";
import type { WindowFindPages } from "./WindowFindPages.svelte";
import type { WindowPeek } from "./WindowPeek.svelte";

// #region Types

/** The window whose shell and workspace supply these reports. */
interface EngineReportSource {
    readonly session: Session;
}

// #endregion

/** Routes shell page reports and applies saved pop-up permissions to the current documents. */
export class WindowEngineReports extends EnginePresentationResponder {
    // #region Variables

    /** The window's find bars, which receive each presentation. */
    private readonly pageFinds: WindowFindPages;

    /** Owns the window's Peek and its readiness. */
    private readonly windowPeek: WindowPeek;

    /** Receives completed stills for the window's tabs. */
    private readonly pictures: TabPictures;

    // #endregion

    // #region Constructors

    /** Listens for the window's shell reports and follows its documents' pop-up decisions. */
    public constructor(
        source: EngineReportSource,
        pageFinds: WindowFindPages,
        windowPeek: WindowPeek,
        pictures: TabPictures,
    ) {
        super();
        this.pageFinds = pageFinds;
        this.windowPeek = windowPeek;
        this.pictures = pictures;
        $effect(() => {
            const session = source.session;
            return session.engine?.peekSnapshot?.attach(session, this);
        });
        $effect(() => {
            const shell = source.session.shell;
            if (!shell) return;
            shell.onPresentation = (bytes) => this.present(source.session, bytes);
            return () => {
                shell.onPresentation = undefined;
            };
        });
        $effect(() => {
            const model = coreState(source.session);
            untrack(() => {
                const { session } = source;
                if (!session.shell) return;
                const pages = [...model.pages.values()].filter(
                    (candidate) => candidate.workspaceId === session.workspaceId && candidate.phase.holdsEnginePage,
                );
                blockedPopups.synchronizePages(session.core, pages, model.sitePermissionRevision);
            });
        });
    }

    // #endregion

    // #region Actions - Presenting

    /** Fans out one decoded shell report in the window's presentation order. */
    private present(session: Session, bytes: Uint8Array): void {
        const presentation = readEnginePresentation(new WireReader(bytes));
        this.pageFinds.presented(presentation);
        this.respond(presentation);
        extensions.presented(session, presentation);
        void blockedPopups.presented(session.core, presentation, session.workspaceId);
    }

    /** Marks a committed Peek navigation. */
    public override pageNavigationCommitted(report: PageNavigationCommitted): void {
        this.windowPeek.committed(report.pageId);
    }

    /** Marks a Peek as painted when its isolated main frame acknowledges first paint. */
    public override contentMessagePosted(report: ContentMessagePosted): void {
        if (PeekPaintMessage.firstContentfulPaint.matches(report)) this.windowPeek.painted(report.pageId);
    }

    /** Presents a request to open a link over its source card. */
    public override peekRequested(report: PeekRequested): void {
        this.windowPeek.requested(report);
    }

    /** Gives a captured still to both picture stores. */
    public override pageCaptured(report: PageCaptured): void {
        this.pictures.received(report);
        pageStills.received(report);
    }

    // #endregion
}
