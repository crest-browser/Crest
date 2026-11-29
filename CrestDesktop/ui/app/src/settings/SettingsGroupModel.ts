import type { SettingsPageSection, SettingsRow } from "@crest/contracts";

import type { SettingsControlView } from "./SettingsControlView";
import type { SettingsPageModel } from "./SettingsPageModel.svelte";

// #region Types

/** One row of the group and the component its control is drawn with. */
export interface SettingsGroupRow {
    readonly row: SettingsRow;
    readonly view: SettingsControlView;
}

// #endregion

/**
 * One group of a Settings page the core describes, as the Mac's grouped form
 * draws a section: its heading, its rows, each by the component its control
 * takes, and the note under it, which is the core's, or else the line a row
 * drawn by hand adds there, as the default browser's status does.
 */
export class SettingsGroupModel {
    // #region Variables

    private readonly section: SettingsPageSection;

    /** The group's rows, in the core's order. */
    public readonly rows: readonly SettingsGroupRow[];

    /** The group's heading, where it has one. */
    public get title(): string | undefined {
        return this.section.title ?? undefined;
    }

    /** The note under the group, where it has one. */
    public get footer(): string | undefined {
        return (
            this.section.footer ??
            this.rows.map((entry) => entry.view.footnote?.text).find((text) => text !== undefined && text !== null) ??
            undefined
        );
    }

    /** Whether every row of the group is disabled by the core, so the whole group waits. */
    public get isDisabled(): boolean {
        return this.rows.length > 0 && this.rows.every((entry) => !entry.row.isEnabled);
    }

    /** Whether the group wraps its rows in a card, or lets an unframed surface draw its own layout. */
    public get isFramed(): boolean {
        return this.title !== undefined || this.footer !== undefined || this.rows.some((entry) => entry.view.isFramed);
    }

    // #endregion

    // #region Constructors

    public constructor(section: SettingsPageSection, page: SettingsPageModel) {
        this.section = section;
        this.rows = section.rows.map((row) => ({ row, view: page.controls.of(row.control) }));
    }

    // #endregion
}
