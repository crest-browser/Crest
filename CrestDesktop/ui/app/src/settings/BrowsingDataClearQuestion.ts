import { WindowQuestion } from "../shell/questions/WindowQuestion";
import type { BrowsingDataClearing, BrowsingDataClearRequest } from "./BrowsingDataClearing.svelte";

/** Asks before clearing what a Space browsed, as the Mac's BrowserClearBrowsingDataSection does. */
export class BrowsingDataClearQuestion extends WindowQuestion {
    // #region Variables

    private readonly clearing: BrowsingDataClearing;
    private readonly request: BrowsingDataClearRequest;

    // #endregion

    // #region Constructors

    /** Asks whether `clearing` should clear what `request` asks, whose categories read `categories` as a list. */
    public constructor(clearing: BrowsingDataClearing, request: BrowsingDataClearRequest, categories: string) {
        super({
            title: `Clear browsing data in “${request.space.settings.name}”?`,
            message: `${request.range.title}: ${categories}. Other Spaces aren’t affected.`,
            confirmTitle: "Clear",
            isDestructive: true,
        });
        this.clearing = clearing;
        this.request = request;
    }

    // #endregion

    // #region Actions - Answers

    public confirm(): void {
        void this.clearing.clear(this.request);
    }

    // #endregion
}
