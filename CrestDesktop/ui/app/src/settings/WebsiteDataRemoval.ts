import type { SpaceState } from "@crest/contracts";

import { WindowQuestion } from "../shell/questions/WindowQuestion";
import type { WebsiteData } from "./space-privacy.svelte";

/** Asks before every site's data in a Space is removed, as the Mac's BrowserWebsiteDataSection does. */
export class WebsiteDataRemoval extends WindowQuestion {
    // #region Variables

    private readonly sites: WebsiteData;

    // #endregion

    // #region Constructors

    /** Asks about `sites`, the data `space` keeps, which its group's other Spaces share where `shared`. */
    public constructor(sites: WebsiteData, space: SpaceState, shared: boolean) {
        super({
            title: `Remove all website data in “${space.settings.name}”?`,
            message: shared
                ? "You’ll be signed out of every site in this Space and the others of its group."
                : "You’ll be signed out of every site in this Space.",
            confirmTitle: "Remove All",
            isDestructive: true,
        });
        this.sites = sites;
    }

    // #endregion

    // #region Actions - Answers

    public confirm(): void {
        this.sites.removeAll();
    }

    // #endregion
}
