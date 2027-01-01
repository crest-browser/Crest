import {
    readImportPagePreview,
    readSetupImportListAnswer,
    type SetupImportListAnswer,
    type SetupImportRow,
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
            const preview = readImportPagePreview(reader);
            this.title = preview.title;
            this.shown = preview.shown;
            this.list = readSetupImportListAnswer(reader);
        });
    }

    // #endregion

    // #region Actions - Preview

    public isShowing(row: SetupImportRow): boolean {
        return this.shown === (row.destinationId ?? row.id);
    }

    public async show(row: SetupImportRow): Promise<void> {
        await this.sendID(this.messages.open, row.id);
    }

    // #endregion
}
