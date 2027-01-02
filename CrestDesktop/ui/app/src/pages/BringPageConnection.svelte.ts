import {
    type ImportPageSnapshot,
    type ImportPageSource,
    readImportPageSnapshot,
    WireWriter,
    writeImportPageSelection,
} from "@crest/contracts";

import type { BringSources } from "../setup/SetupImportModel.svelte";
import { PageConnection } from "./PageConnection";

/** The local browser list has no paths or profile data. */
export class BringPageConnection extends PageConnection implements BringSources {
    // #region Variables

    public snapshot = $state.raw<ImportPageSnapshot | null>(null);

    // #endregion

    // #region Constructors

    public constructor() {
        super();
        this.receive((reader) => {
            this.snapshot = readImportPageSnapshot(reader);
        });
    }

    // #endregion

    // #region Actions - Sources

    public async look(): Promise<void> {
        await this.post(this.messages.scan);
    }

    public async retry(): Promise<void> {
        await this.post(this.messages.retry);
    }

    public async choose(source: ImportPageSource): Promise<void> {
        await this.post(this.messages.choose, this.identity(source));
    }

    public async leaveOut(source: ImportPageSource): Promise<void> {
        await this.post(this.messages.leave, this.identity(source));
    }

    private identity(source: ImportPageSource): string {
        const writer = new WireWriter();
        writeImportPageSelection(writer, {
            index: this.snapshot?.sources.indexOf(source) ?? -1,
            application: source.application,
        });
        return this.encode(writer);
    }

    // #endregion
}
