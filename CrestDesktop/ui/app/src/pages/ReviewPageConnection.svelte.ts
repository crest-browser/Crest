import {
    readSetupImportListAnswer,
    type SetupImportListAnswer,
    type SetupImportRow,
    WireWriter,
} from "@crest/contracts";

import type { ImportRows } from "../setup/SetupImportModel.svelte";
import { PageConnection } from "./PageConnection";

export class ReviewPageConnection extends PageConnection implements ImportRows {
    // #region Variables

    public title = $state("");
    public list = $state.raw<SetupImportListAnswer | null>(null);
    private shown = $state<string | null>(null);

    // #endregion

    // #region Constructors

    public constructor() {
        super();
        this.receive((reader) => {
            this.title = reader.readString();
            this.shown = reader.readPresence() ? reader.readGuid() : null;
            this.list = readSetupImportListAnswer(reader);
        });
    }

    // #endregion

    // #region Actions - Preview

    public isShowing(row: SetupImportRow): boolean {
        return this.shown === (row.destinationId ?? row.id);
    }

    public async show(row: SetupImportRow): Promise<void> {
        const writer = new WireWriter();
        writer.writeGuid(row.id);
        await this.post(this.messages.open, this.encode(writer));
    }

    // #endregion
}
