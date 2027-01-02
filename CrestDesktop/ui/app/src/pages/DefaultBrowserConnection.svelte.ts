import { DefaultBrowserReading, type DefaultBrowserStatusPage } from "@crest/contracts";

import type { DefaultBrowserStatus } from "../settings/DefaultBrowserCheck.svelte";
import { PageConnection } from "./PageConnection";

/** Setup and General share the host's reading and system prompt. */
export class DefaultBrowserConnection extends PageConnection implements DefaultBrowserStatus {
    // #region Variables

    protected status = $state.raw<DefaultBrowserStatusPage>();
    public readonly reading = $derived(this.status?.display.reading ?? DefaultBrowserReading.unchecked);
    public readonly tone = $derived(this.reading.tone?.name ?? "quiet");
    public readonly request = $derived(this.status?.display.request ?? null);
    public readonly detail = $derived(this.status?.detail ?? null);
    public readonly isChecking = $derived(this.status?.isChecking ?? true);
    public readonly canRequest = $derived(!this.isChecking);

    // #endregion

    // #region Actions - Default browser

    public async refresh(): Promise<void> {
        await this.post(this.messages.check);
    }

    public requestDefault(): void {
        void this.post(this.messages.request);
    }

    // #endregion
}
