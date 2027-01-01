import { readHomePageSnapshot } from "@crest/contracts";

import type { HomeChoices } from "../setup/pages/SetupHomePageModel.svelte";
import { DefaultBrowserConnection } from "./DefaultBrowserConnection.svelte";

export class HomePageConnection extends DefaultBrowserConnection implements HomeChoices {
    // #region Variables

    public catalog = $state.raw<HomeChoices["catalog"]>(null);
    public lists = $state.raw<HomeChoices["lists"]>(null);
    public readonly check = this;

    // #endregion

    // #region Constructors

    public constructor() {
        super();
        this.receive((reader) => {
            const snapshot = readHomePageSnapshot(reader);
            this.status = snapshot.status;
            this.catalog = snapshot;
            this.lists = snapshot;
        });
    }

    // #endregion
}
