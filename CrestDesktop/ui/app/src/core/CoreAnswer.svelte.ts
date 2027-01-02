import { untrack } from "svelte";

import {
    type AnswerOfQuery,
    type Change,
    type ChangeResponder,
    isQueryRefreshedBy,
    type Query,
    type Rejection,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { QueryConnection } from "../Session";
import { AnswerRefreshCheck } from "./AnswerRefreshCheck";
import type { PreparedAnswer } from "./PreparedAnswer";

/**
 * Holds the core's latest reactive answer to a query built from reactive
 * inputs. Re-asks only when the question differs, `refresh()` is called, or a
 * core batch carries a change the query declares refreshes it; ignores
 * out-of-order responses so an older answer never overwrites a newer one, and
 * surfaces pending state and core refusals. One handed an answer asked
 * ahead (`PreparedAnswer`) holds it from the start, so what shows it is
 * drawn whole at once, and asks again only if that answer may be behind.
 */
export class CoreAnswer<Q extends Query> {
    // #region Variables

    private readonly session: QueryConnection;
    private readonly buildQuestion: () => Q | null;
    /** A scope answers false for an unrelated change, null for a retired
     * question and otherwise follows the core's refresh declaration. */
    private readonly refreshScope: ChangeResponder<Q, boolean | null> | null;
    private readonly refreshCheck: AnswerRefreshCheck;
    private latest = $state.raw<AnswerOfQuery<Q> | null>(null);
    private answeredBytes = $state.raw<Uint8Array | null>(null);
    private answered = $state.raw<Q | null>(null);
    private pending = $state(false);
    private refused = $state.raw<Rejection | null>(null);
    private revision = $state(0);
    private answerRevision = $state<number | null>(null);
    private askedQuestion: Q | null = null;
    private askedBytes: Uint8Array | null = null;
    private askedRevision = -1;
    private generation = 0;

    /** Whether the last answer still owns the active question. */
    public get isFresh(): boolean {
        return this.latest !== null && this.answerRevision === this.revision;
    }

    /** The latest accepted answer, or null before the first answer or when no question is active. */
    public get current(): AnswerOfQuery<Q> | null {
        return this.latest;
    }

    /** The question the latest accepted answer answers, which may be older than the one asked now. */
    public get answeredQuestion(): Q | null {
        return this.answered;
    }

    /** Whether a query is currently in flight. */
    public get isPending(): boolean {
        return this.pending;
    }

    /** The refusal the core returned for the latest query, or null when it succeeded. */
    public get refusal(): Rejection | null {
        return this.refused;
    }

    // #endregion

    // #region Constructors

    public constructor(
        session: QueryConnection,
        buildQuestion: () => Q | null,
        prepared: PreparedAnswer<Q> | null = null,
        refreshScope: ChangeResponder<Q, boolean | null> | null = null,
    ) {
        this.session = session;
        this.buildQuestion = buildQuestion;
        this.refreshScope = refreshScope;
        this.refreshCheck = new AnswerRefreshCheck(session.core, session.shell === null);
        if (prepared) this.hold(prepared);
        $effect(() => this.observe());
        $effect(() => this.sync());
    }

    // #endregion

    // #region Actions - Querying

    /** The latest accepted answer if it answers this exact question. */
    public currentFor(question: Q): AnswerOfQuery<Q> | null {
        return this.answeredBytes && this.sameBytes(this.session.core.prepareQuery(question).bytes, this.answeredBytes)
            ? this.latest
            : null;
    }

    /** The answer for this question only while its latest request has succeeded and no refresh is due. */
    public freshFor(question: Q): AnswerOfQuery<Q> | null {
        return this.answerRevision === this.revision ? this.currentFor(question) : null;
    }

    /** Re-asks the current question even when neither the core nor reactive inputs changed. */
    public refresh(): void {
        this.revision += 1;
    }

    /** Starts from `prepared`'s answer, as if it had asked its question itself, unless that answer may be behind. */
    public hold(prepared: PreparedAnswer<Q>): void {
        this.refreshCheck.invalidate();
        this.generation += 1;
        this.pending = false;
        this.refused = null;
        this.latest = prepared.answer;
        this.answered = prepared.question;
        this.askedQuestion = prepared.question;
        this.answeredBytes = this.session.core.prepareQuery(prepared.question).bytes;
        this.askedBytes = prepared.isStale ? null : this.answeredBytes;
        this.askedRevision = this.revision;
        this.answerRevision = prepared.isStale ? null : this.revision;
    }

    private observe(): () => void {
        const unsubscribe = this.session.core.state?.subscribe?.((changes) => this.onBatch(changes));
        return () => {
            unsubscribe?.();
            this.generation += 1;
            this.refreshCheck.invalidate();
        };
    }

    private sync(): void {
        const revision = this.revision;
        const question = this.buildQuestion();
        untrack(() => this.reconcile(question, revision));
    }

    private reconcile(question: Q | null, revision: number): void {
        const request = question && this.session.core.prepareQuery(question);
        const encoded = request?.bytes ?? null;
        if (revision === this.askedRevision && this.sameBytes(encoded, this.askedBytes)) return;
        this.askedQuestion = question;
        this.askedBytes = encoded;
        this.askedRevision = revision;
        this.refreshCheck.invalidate();
        this.ask(question, request?.ask);
    }

    private onBatch(changes: readonly Change[]): void {
        const question = this.askedQuestion;
        if (question === null) return;
        let refresh = false;
        for (const change of changes) {
            if (!isQueryRefreshedBy(question, change)) continue;
            const applies = this.refreshScope?.respond(change, question);
            // A retired question can never produce fresh rows again. Keep
            // drawing the old rows until the presenter asks its replacement.
            if (applies === null) {
                this.refreshCheck.invalidate();
                this.generation++;
                this.pending = false;
                this.askedRevision = -1;
                this.askedQuestion = null;
                this.askedBytes = null;
                this.answerRevision = null;
                return;
            }
            if (applies !== false) refresh = true;
        }
        if (refresh) {
            this.refreshCheck.invalidate();
            this.refresh();
            return;
        }
        if (this.pending || (this.latest === null && this.refused === null)) return;
        this.refreshCheck.verify(question, this.latest, this.refused, changes);
    }

    private ask(question: Q | null, ask?: () => Promise<AnswerOfQuery<Q>>): void {
        const requestId = ++this.generation;
        this.answerRevision = null;
        if (!question || !ask) {
            this.answeredBytes = null;
            this.latest = null;
            this.answered = null;
            this.refused = null;
            this.pending = false;
            return;
        }
        this.pending = true;
        void ask().then(
            (answer) => this.accept(requestId, question, answer),
            (error: unknown) => this.reject(requestId, error),
        );
    }

    private accept(requestId: number, question: Q, answer: AnswerOfQuery<Q>): void {
        if (requestId !== this.generation) return;
        this.latest = answer;
        this.answered = question;
        this.answeredBytes = this.askedBytes;
        this.refused = null;
        this.pending = false;
        this.answerRevision = this.askedRevision;
    }

    private reject(requestId: number, error: unknown): void {
        if (requestId !== this.generation) return;
        this.pending = false;
        if (error instanceof CoreRejection) {
            this.refused = error.rejection;
            return;
        }
        throw error;
    }

    private sameBytes(left: Uint8Array | null, right: Uint8Array | null): boolean {
        if (left === right) return true;
        if (left === null || right === null || left.byteLength !== right.byteLength) return false;
        for (let index = 0; index < left.byteLength; index += 1) {
            if (left[index] !== right[index]) return false;
        }
        return true;
    }

    // #endregion
}
