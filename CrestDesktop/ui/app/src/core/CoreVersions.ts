import type { CoreState } from "@crest/core-client";

import type { Session } from "../Session";
import { FollowedStore } from "./FollowedStore";

/**
 * A session's read model and development engine, followed by Svelte: each
 * one's version moves with every batch it publishes, so an expression that
 * reads the version runs again after each. One follows each session, made
 * the first time anything reads it.
 */
export class CoreVersions {
    // #region Static Variables

    private static readonly bySession = new WeakMap<Session, CoreVersions>();

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly core: FollowedStore<number>;
    private readonly engine: FollowedStore<number>;

    /** The read model's version, which follows every batch the core publishes. */
    public get coreVersion(): number {
        return this.core.current;
    }

    /** The development engine's frames' version, followed as the core's is; nothing without that engine. */
    public get engineVersion(): number {
        return this.engine.current;
    }

    /** The read model, after reading its version so the reader follows it. */
    private get state(): CoreState {
        void this.coreVersion;
        return this.session.core.state;
    }

    // #endregion

    // #region Constructors

    private constructor(session: Session) {
        this.session = session;
        this.core = new FollowedStore(
            (listener) => session.core.state.subscribe(listener),
            () => session.core.state.version,
        );
        this.engine = new FollowedStore(
            (listener) => session.engine?.subscribe(listener) ?? ((): void => {}),
            () => session.engine?.version ?? 0,
        );
    }

    // #endregion

    // #region Actions - Following

    /** What follows `session`. */
    public static of(session: Session): CoreVersions {
        let versions = CoreVersions.bySession.get(session);
        if (!versions) {
            versions = new CoreVersions(session);
            CoreVersions.bySession.set(session, versions);
        }
        return versions;
    }

    /**
     * The read model's version, followed: read inside a `$derived`, an
     * `$effect` or a template expression, that expression runs again after
     * each batch. An expression that reads the read model, itself or through
     * another object, reads this first, as
     * `$derived.by(() => (useCoreVersion(session), session.core.state.pages.get(id)))`.
     */
    public static coreVersion(session: Session): number {
        return CoreVersions.of(session).coreVersion;
    }

    /**
     * The read model, followed as `coreVersion` follows it. Its maps change in
     * place, so derive what is read from it: a record keeps its identity until
     * the core replaces it, and a derived record moves only then.
     */
    public static coreState(session: Session): CoreState {
        return CoreVersions.of(session).state;
    }

    /** The development engine's frames' version, followed as `coreVersion` follows the core's. */
    public static engineVersion(session: Session): number {
        return CoreVersions.of(session).engineVersion;
    }

    // #endregion
}
