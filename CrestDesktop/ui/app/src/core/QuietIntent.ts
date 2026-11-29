import type { Intent } from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../boot";

/**
 * Sends an intent whose refusal changes nothing, as the Mac's sidebar
 * ignores one: what it asked of a tab or folder that went meanwhile simply
 * does not happen. Anything but a refusal is a bug worth seeing.
 */
export class QuietIntent {
    // #region Actions - Sending

    /** Sends `intent` through `session`'s core; answers whether the core took it. */
    public static send(session: Session, intent: Intent): Promise<boolean> {
        return session.core.send(intent).then(
            () => true,
            (error: unknown) => {
                if (error instanceof CoreRejection) return false;
                throw error;
            },
        );
    }

    // #endregion
}
