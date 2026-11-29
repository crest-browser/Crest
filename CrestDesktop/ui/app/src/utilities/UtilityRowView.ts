import type { Component } from "svelte";

import {
    type ArchivedTabState,
    type HistoryEntryState,
    type UtilityListRow,
    type UtilitySurface,
    UtilitySurfaceKinds,
} from "@crest/contracts";

import type { Session } from "../boot";
import type { Downloads } from "../Downloads.svelte";
import ArchiveRow from "./ArchiveRow.svelte";
import DownloadListRow from "./DownloadListRow.svelte";
import HistoryRow from "./HistoryRow.svelte";

// #region Types

/** Shared props accepted by every surface's row component inside `UtilityList`. */
export interface UtilityRowProps {
    readonly row: UtilityListRow;
    readonly session: Session;
    readonly downloads: Downloads | null;
    readonly onRestore: (archived: ArchivedTabState) => void;
    readonly onOpenHistory: (entry: HistoryEntryState) => void;
}

// #endregion

/**
 * Pairs each `UtilitySurface` with the Svelte component that draws its rows so
 * `UtilityList` renders rows polymorphically without branching on surface kind.
 */
export class UtilityRowView {
    // #region Static Variables

    public static readonly archive = new UtilityRowView(ArchiveRow);
    public static readonly history = new UtilityRowView(HistoryRow);
    public static readonly downloads = new UtilityRowView(DownloadListRow);

    private static readonly byKind: Readonly<Record<UtilitySurfaceKinds, UtilityRowView>> = {
        [UtilitySurfaceKinds.Archive]: UtilityRowView.archive,
        [UtilitySurfaceKinds.History]: UtilityRowView.history,
        [UtilitySurfaceKinds.Downloads]: UtilityRowView.downloads,
    };

    // #endregion

    // #region Variables

    public readonly component: Component<UtilityRowProps>;

    // #endregion

    // #region Constructors

    private constructor(component: Component<UtilityRowProps>) {
        this.component = component;
    }

    // #endregion

    // #region Actions - Lookup

    /** The row view pairing `surface` with its Svelte row component. */
    public static of(surface: UtilitySurface): UtilityRowView {
        return UtilityRowView.byKind[surface.kind];
    }

    // #endregion
}
