import {
    readSetupSpaceListAnswer,
    type SetupDraftSpace,
    type SetupSpaceListAnswer,
    WireWriter,
} from "@crest/contracts";

import type { SetupSpaceRows } from "../setup/pages/SetupSpacesPageModel.svelte";
import { PageConnection } from "./PageConnection";

export class SpacesPageConnection extends PageConnection implements SetupSpaceRows {
    // #region Variables

    public list = $state.raw<SetupSpaceListAnswer | null>(null);
    public error = $state<string | null>(null);

    // #endregion

    // #region Constructors

    public constructor() {
        super();
        this.receive((reader) => {
            this.error = reader.readString() || null;
            this.list = readSetupSpaceListAnswer(reader);
        });
    }

    // #endregion

    // #region Actions - Spaces

    public open(space: SetupDraftSpace): void {
        void this.post(this.messages.open, this.identity(space.spaceId));
    }

    public openMenu(event: MouseEvent, space: SetupDraftSpace): void {
        event.preventDefault();
        void this.post(this.messages.menu, this.identity(space.spaceId));
    }

    public add(fromSpaceId: string | null): void {
        void this.post(this.messages.add, fromSpaceId ? this.identity(fromSpaceId) : "");
    }

    private identity(id: string): string {
        const writer = new WireWriter();
        writer.writeGuid(id);
        return this.encode(writer);
    }

    // #endregion
}
