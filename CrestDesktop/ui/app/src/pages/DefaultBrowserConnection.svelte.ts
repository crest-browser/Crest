import {
    type DefaultBrowserDisplay,
    DefaultBrowserReading,
    readDefaultBrowserDisplay,
    type WireReader,
} from "@crest/contracts";

import type { DefaultBrowserStatus } from "../settings/DefaultBrowserCheck.svelte";
import { PageConnection } from "./PageConnection";

/** Setup and General share the host's reading and system prompt. */
export class DefaultBrowserConnection extends PageConnection implements DefaultBrowserStatus {
    // #region Variables

    private display = $state.raw<DefaultBrowserDisplay>();
    public readonly reading = $derived(this.display?.reading ?? DefaultBrowserReading.unchecked);
    public readonly tone = $derived(this.reading.tone?.name ?? "quiet");
    public readonly request = $derived(this.display?.request ?? null);
    public detail = $state<string | null>(null);
    public isChecking = $state(true);
    public readonly canRequest = $derived(!this.isChecking);

    // #endregion

    // #region Actions - Default browser

    protected readDefaultBrowser(reader: WireReader): void {
        this.display = readDefaultBrowserDisplay(reader);
        this.detail = reader.readString() || null;
        this.isChecking = reader.readBool();
    }

    public async refresh(): Promise<void> {
        await this.post(this.messages.check);
    }

    public requestDefault(): void {
        void this.post(this.messages.request);
    }

    // #endregion
}
