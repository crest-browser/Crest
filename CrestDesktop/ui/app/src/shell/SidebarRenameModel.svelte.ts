import { MenuLabel, SidebarChromeLabel } from "@crest/contracts";

import type { SidebarDialog } from "./Sidebar/WindowSidebar.svelte";

/** Notifies the dialog host once the rename finishes or cancels. */
export interface SidebarRenameHost {
    done(): void;
}

/** Holds the draft title and confirmation for renaming a tab, folder or split in a dialog. */
export class SidebarRenameModel {
    // #region Variables

    private readonly dialog: SidebarDialog;
    private readonly host: SidebarRenameHost;

    /** The title currently typed into the dialog field. */
    public title: string;

    /** The dialog heading. */
    public get heading(): string {
        return this.dialog.heading;
    }

    /** The primary confirm button label. */
    public get confirmLabel(): string {
        return MenuLabel.rename.text;
    }

    /** The secondary cancel button label. */
    public get cancelLabel(): string {
        return SidebarChromeLabel.cancel.text;
    }

    /** The input field's placeholder and accessible name. */
    public get fieldLabel(): string {
        return this.dialog.fieldLabel;
    }

    // #endregion

    // #region Constructors

    /** Prepares a rename seeded with the title `dialog` starts from. */
    public constructor(dialog: SidebarDialog, host: SidebarRenameHost) {
        this.dialog = dialog;
        this.host = host;
        this.title = $state(dialog.title);
    }

    // #endregion

    // #region Actions - Rename

    /** Keeps the new title and closes the dialog. */
    public commit(): void {
        this.dialog.rename(this.title);
        this.host.done();
    }

    /** Dismisses the dialog without renaming. */
    public cancel(): void {
        this.host.done();
    }

    // #endregion
}
