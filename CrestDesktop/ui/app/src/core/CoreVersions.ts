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
    public get state(): CoreState {
        void this.coreVersion;
        return this.session.core.state;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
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
}
