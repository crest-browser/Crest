import type { EngineEvent } from "@crest/contracts";

import type { CrestCore } from "./CrestCore";

/** An engine registered with the core, which reports what happens to its pages. */
export class RegisteredEngine {
    // #region Variables

    /** The 64-bit engine handle assigned by the core. */
    public readonly handle: bigint;

    /** The core instance this engine is registered with. */
    public readonly core: CrestCore;

    // #endregion

    // #region Constructors

    /** Creates a registered engine handle bound to `core`. */
    public constructor(handle: bigint, core: CrestCore) {
        this.handle = handle;
        this.core = core;
    }

    // #endregion

    // #region Actions - Reporting

    /** Reports an engine `event` to the core and drains any resulting changes. */
    public report(event: EngineEvent): Promise<void> {
        return this.core.report(this, event);
    }

    // #endregion
}
