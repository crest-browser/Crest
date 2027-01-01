import { readContentBlockingLevel, readSearchProvider } from "@crest/contracts";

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
            this.readDefaultBrowser(reader);
            this.catalog = {
                default: readSearchProvider(reader),
                defaultChoices: reader.readList(() => readSearchProvider(reader)),
            };
            this.lists = { level: readContentBlockingLevel(reader), isCustomized: reader.readBool() };
        });
    }

    // #endregion
}
