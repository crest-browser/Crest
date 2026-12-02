import type { Intent } from "@crest/contracts";
import type { CrestCore } from "@crest/core-client";

import type { CoreConnection } from "../Session";

/** Sends an edit through Settings, retaining the value the core reports if it refuses the edit. */
export class SettingsIntent {
    // #region Variables

    private readonly core: CrestCore;

    // #endregion

    // #region Constructors

    /** Sends to the core that owns this Settings surface. */
    public constructor(connection: CoreConnection) {
        this.core = connection.core;
    }

    // #endregion

    // #region Actions - Sending

    /** Sends the edit, leaving any refusal with the current core value. */
    public send(intent: Intent): void {
        void this.core.send(intent).catch(() => {});
    }

    // #endregion
}
