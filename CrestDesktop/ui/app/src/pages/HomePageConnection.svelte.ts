import {
    type DefaultBrowserDisplay,
    DefaultBrowserReading,
    readContentBlockingLevel,
    readDefaultBrowserDisplay,
    readSearchProvider,
} from "@crest/contracts";

import type { HomeChoices } from "../setup/pages/SetupHomePageModel.svelte";
import { PageConnection } from "./PageConnection";

/** The host checks the system default and shows the system prompt. */
export class HomePageConnection extends PageConnection implements HomeChoices {
    // #region Variables

    private display = $state.raw<DefaultBrowserDisplay>();
    public catalog = $state.raw<HomeChoices["catalog"]>(null);
    public lists = $state.raw<HomeChoices["lists"]>(null);
    public readonly check = this;
    public readonly reading = $derived(this.display?.reading ?? DefaultBrowserReading.unchecked);
    public readonly tone = $derived(this.reading.tone?.name ?? "quiet");
    public readonly request = $derived(this.display?.request ?? null);
    public detail = $state<string | null>(null);
    public isChecking = $state(true);
    public readonly canRequest = $derived(!this.isChecking);

    // #endregion

    // #region Constructors

    public constructor() {
        super();
        this.receive((reader) => {
            this.display = readDefaultBrowserDisplay(reader);
            this.detail = reader.readString() || null;
            this.isChecking = reader.readBool();
            this.catalog = {
                default: readSearchProvider(reader),
                defaultChoices: reader.readList(() => readSearchProvider(reader)),
            };
            this.lists = { level: readContentBlockingLevel(reader), isCustomized: reader.readBool() };
        });
    }

    // #endregion

    // #region Actions - Default browser

    public async refresh(): Promise<void> {
        await this.messages.check.postMessage("");
    }

    public requestDefault(): void {
        void this.messages.request.postMessage("");
    }

    // #endregion
}
