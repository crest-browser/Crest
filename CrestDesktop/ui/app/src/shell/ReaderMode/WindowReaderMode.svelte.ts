import { untrack } from "svelte";
import { SvelteMap } from "svelte/reactivity";

import {
    type ContentScriptEvaluated,
    EnginePresentationResponder,
    EvaluateContentScript,
    type PageLoadingChanged,
    type PageNavigationCommitted,
    type PageNavigationFailed,
    type PageNavigationStarted,
    type PageRendererGone,
    type PageState,
    ReaderModeBridge,
    ReaderModeState,
    type ReaderModeStep,
    type ReaderModeSteps,
} from "@crest/contracts";

import type { Session } from "../../Session";
import { WindowNotices } from "../../WindowNotices";

// #region Types

interface ReaderPageSource {
    readonly page: PageState | null;
}

interface ReaderEvaluation {
    readonly id: string;
    readonly key: string;
    readonly step: ReaderModeStep;
}

// #endregion

/** The window's isolated Reader sessions, as the Mac's BrowserReaderModeSession keeps them per live page. */
export class WindowReaderMode extends EnginePresentationResponder {
    // #region Static Variables

    private static readonly windows = new WeakMap<Session, WindowReaderMode>();
    /** The shell's direct address for the primary main frame's current document. */
    private static readonly mainFrame = "main";

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly source: ReaderPageSource;
    private readonly states = new SvelteMap<string, ReaderModeState>();
    private readonly documentKeys = new Map<string, string>();
    private readonly evaluations = new Map<string, ReaderEvaluation>();
    private steps = $state.raw<ReaderModeSteps>();

    // #endregion

    // #region Constructors

    public constructor(session: Session, source: ReaderPageSource) {
        super();
        this.session = session;
        this.source = source;
        WindowReaderMode.windows.set(session, this);
        if (!session.shell) return;

        void session.core.query(ReaderModeBridge()).then(
            (steps) => (this.steps = steps),
            () => undefined,
        );
        $effect(() => {
            const page = source.page;
            const pages = session.state.pages;
            const steps = this.steps;
            untrack(() => {
                for (const pageId of this.states.keys()) {
                    if (!pages.has(pageId)) this.forget(pageId);
                }
                if (steps && page?.live.url && !this.states.has(page.id)) this.probe(page.id);
            });
        });
    }

    // #endregion

    // #region Actions - Commands

    public static of(session: Session): WindowReaderMode | undefined {
        return WindowReaderMode.windows.get(session);
    }

    public state(pageId: string | null): ReaderModeState {
        return (pageId && this.states.get(pageId)) || ReaderModeState.unavailable;
    }

    public toggle(pageId: string): void {
        const state = this.state(pageId);
        const key = this.documentKeys.get(pageId);
        if (!this.steps || !state.canToggle || !key || this.evaluations.has(pageId)) return;
        this.evaluate(pageId, key, state.isActive ? this.steps.hide : this.steps.show);
    }

    // #endregion

    // #region Actions - Documents

    public override pageNavigationStarted(report: PageNavigationStarted): void {
        this.invalidate(report.pageId);
    }

    public override pageNavigationFailed(report: PageNavigationFailed): void {
        this.invalidate(report.pageId);
    }

    public override pageRendererGone(report: PageRendererGone): void {
        this.invalidate(report.pageId);
    }

    public override pageNavigationCommitted(report: PageNavigationCommitted): void {
        if (!report.isLoading) this.probe(report.pageId);
    }

    public override pageLoadingChanged(report: PageLoadingChanged): void {
        if (!report.isLoading) this.probe(report.pageId);
    }

    private probe(pageId: string): void {
        if (!this.steps || !this.follows(pageId) || this.state(pageId).isActive) return;
        const current = this.evaluations.get(pageId);
        if (current && current.step !== this.steps.probe) return;
        this.evaluate(pageId, crypto.randomUUID(), this.steps.probe);
    }

    private follows(pageId: string): boolean {
        return this.states.has(pageId) || this.source.page?.id === pageId;
    }

    private invalidate(pageId: string): void {
        if (!this.follows(pageId)) return;
        this.forget(pageId);
        this.states.set(pageId, ReaderModeState.unavailable);
    }

    private forget(pageId: string): void {
        this.states.delete(pageId);
        this.documentKeys.delete(pageId);
        this.evaluations.delete(pageId);
    }

    // #endregion

    // #region Actions - Evaluating

    private evaluate(pageId: string, key: string, step: ReaderModeStep): void {
        const evaluation = { id: crypto.randomUUID(), key, step };
        this.evaluations.set(pageId, evaluation);
        this.states.set(pageId, step.pending);
        void this.session.core
            .request(
                EvaluateContentScript({
                    pageId,
                    evaluationId: evaluation.id,
                    source: `const documentKey = ${JSON.stringify(key)};\n${step.source}`,
                    frameId: WindowReaderMode.mainFrame,
                }),
            )
            .catch(() => false)
            .then((accepted) => {
                if (!accepted) this.settle(pageId, evaluation.id, null);
            });
    }

    public override contentScriptEvaluated(report: ContentScriptEvaluated): void {
        this.settle(report.pageId, report.evaluationId, report.json);
    }

    private settle(pageId: string, evaluationId: string, json: string | null): void {
        const evaluation = this.evaluations.get(pageId);
        if (!evaluation || evaluation.id !== evaluationId) return;
        this.evaluations.delete(pageId);
        const { step, key } = evaluation;
        const answer: unknown = json === null ? null : JSON.parse(json);
        const state = answer === true ? step.success : answer === false ? ReaderModeState.unavailable : step.failure;
        this.states.set(pageId, state);
        if (state.canToggle) this.documentKeys.set(pageId, key);
        if (step.failureMessage && answer !== true && state === step.failure)
            WindowNotices.shared.postFailure(step.failureMessage);
    }

    // #endregion
}
