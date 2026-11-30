import { type FolderState, SidebarChromeLabel } from "@crest/contracts";

import { SpecialKey } from "../../core/SpecialKey";

/** Reactive inputs and toggle action supplied to a sidebar folder or group row. */
export interface FolderRowSource {
    readonly folder: FolderState;
    readonly renaming: boolean;
    toggle(event: MouseEvent | KeyboardEvent): void;
}

/**
 * Presentation labels and keyboard activation for a sidebar folder or group row.
 */
export class FolderRowModel {
    // #region Variables

    private readonly source: FolderRowSource;

    /** The placeholder and accessible name for the folder or group's inline rename field. */
    public get renamePlaceholder(): string {
        return this.source.folder.isGroup ? SidebarChromeLabel.groupName.text : SidebarChromeLabel.folderName.text;
    }

    // #endregion

    // #region Constructors

    /** Creates the lightweight presentation helper for one folder or group row. */
    public constructor(source: FolderRowSource) {
        this.source = source;
    }

    // #endregion

    // #region Actions - Interaction

    /** Opens or closes the folder on Return or Space when the row itself holds focus. */
    public keyDown(event: KeyboardEvent): void {
        if (this.source.renaming || event.target !== event.currentTarget) return;
        if (!SpecialKey.returnKey.matches(event) && !SpecialKey.space.matches(event)) return;
        event.preventDefault();
        this.source.toggle(event);
    }

    // #endregion
}
