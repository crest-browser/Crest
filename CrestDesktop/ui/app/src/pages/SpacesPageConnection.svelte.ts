import { readSetupSpaceListAnswer, type SetupDraftSpace, type SetupSpaceListAnswer } from "@crest/contracts";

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
        void this.sendID(this.messages.open, space.spaceId);
    }

    public openMenu(event: MouseEvent, space: SetupDraftSpace): void {
        event.preventDefault();
        void this.sendID(this.messages.menu, space.spaceId);
    }

    public add(fromSpaceId: string | null): void {
        if (fromSpaceId) void this.sendID(this.messages.add, fromSpaceId);
        else void this.post(this.messages.add);
    }

    // #endregion
}
