import { untrack } from "svelte";

import type { AnswerOfQuery, Query, Rejection } from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../boot";
import { useCoreVersion } from "../use-core";

/**
 * Holds the core's latest reactive answer to a query built from reactive
 * inputs. Re-asks whenever the inputs or the core's read model change, ignores
 * out-of-order responses so an older answer never overwrites a newer one, and
 * surfaces pending state and core refusals.
 */
export class CoreAnswer<Q extends Query> {
    // #region Variables

    private readonly session: Session;
    private readonly buildQuestion: () => Q | null;
    private latest = $state.raw<AnswerOfQuery<Q> | null>(null);
    private pending = $state(false);
    private refused = $state.raw<Rejection | null>(null);
    private revision = $state(0);
    private generation = 0;

    /** The latest accepted answer, or null before the first answer or when no question is active. */
    public get current(): AnswerOfQuery<Q> | null {
        return this.latest;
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

    public constructor(session: Session, buildQuestion: () => Q | null) {
        this.session = session;
        this.buildQuestion = buildQuestion;
        $effect(() => this.sync());
    }

    // #endregion

    // #region Actions - Querying

    /** Re-asks the current question even when neither the core nor reactive inputs changed. */
    public refresh(): void {
        this.revision += 1;
    }

    private sync(): () => void {
        useCoreVersion(this.session);
        void this.revision;
        const question = this.buildQuestion();
        untrack(() => this.ask(question));
        return () => {
            this.generation += 1;
        };
    }

    private ask(question: Q | null): void {
        const requestId = ++this.generation;
        if (question === null) {
            this.latest = null;
            this.refused = null;
            this.pending = false;
            return;
        }
        this.pending = true;
        void this.session.core.query(question).then(
            (answer) => this.accept(requestId, answer),
            (error: unknown) => this.reject(requestId, error),
        );
    }

    private accept(requestId: number, answer: AnswerOfQuery<Q>): void {
        if (requestId !== this.generation) return;
        this.latest = answer;
        this.refused = null;
        this.pending = false;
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

    // #endregion
}
