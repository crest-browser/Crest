import { ResetSpacePermissions, type SpaceState } from "@crest/contracts";

import type { Session } from "../boot";
import { IntentQuestion } from "../shell/questions/IntentQuestion";

/** Asks before every site's saved choice in a Space is forgotten, as the Mac's BrowserSavedSitePermissionSection does. */
export class SitePermissionsReset extends IntentQuestion {
    // #region Constructors

    /** Asks about `space`, whose saved choices its group's other Spaces share where `shared`. */
    public constructor(session: Session, space: SpaceState, shared: boolean) {
        super(
            session,
            {
                title: "Reset All",
                message: shared
                    ? "Makes every site ask again in this Space and the others of its group"
                    : "Makes every site ask again in this Space",
                confirmTitle: "Reset All",
                isDestructive: true,
            },
            ResetSpacePermissions({ spaceId: space.id }),
        );
    }

    // #endregion
}
