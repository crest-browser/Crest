import { type ImportSource, readImportPageSnapshot, WireWriter, writeImportPageSelection } from "@crest/contracts";

import type { BringSources } from "../setup/SetupImportModel.svelte";
import { PageConnection } from "./PageConnection";

// #region Types

interface Source extends ImportSource {
    readonly selected: boolean;
    readonly detail: string | null;
}

// #endregion

/** The local browser list has no paths or profile data. */
export class BringPageConnection extends PageConnection implements BringSources {
    // #region Variables

    public sources = $state.raw<Source[]>([]);
    public working = $state(false);
    public looked = $state(false);
    public reading = $state(false);
    public canRetry = $state(false);
    public failure = $state<string | null>(null);
    public readonly noBrowsers = $derived(this.looked && this.sources.length === 0);
    public readonly searching = false;

    // #endregion

    // #region Constructors

    public constructor() {
        super();
        this.receive((reader) => {
            const snapshot = readImportPageSnapshot(reader);
            this.working = snapshot.working;
            this.looked = snapshot.looked;
            this.reading = snapshot.reading;
            this.failure = snapshot.failure;
            this.canRetry = snapshot.canRetry;
            this.sources = snapshot.sources.map(({ application, title, selected, detail }) => ({
                ...application,
                title,
                selected,
                detail,
            }));
        });
    }

    // #endregion

    // #region Actions - Sources

    public isChosen(source: Source): boolean {
        return source.selected;
    }

    public status(source: Source): string | null {
        return source.detail || null;
    }

    public async look(): Promise<void> {
        await this.post(this.messages.scan);
    }

    public async retry(): Promise<void> {
        await this.post(this.messages.retry);
    }

    public async choose(source: Source): Promise<void> {
        await this.post(this.messages.choose, this.identity(source));
    }

    public async leaveOut(source: Source): Promise<void> {
        await this.post(this.messages.leave, this.identity(source));
    }

    private identity(source: Source): string {
        const writer = new WireWriter();
        writeImportPageSelection(writer, { index: this.sources.indexOf(source), application: source });
        return this.encode(writer);
    }

    // #endregion
}
