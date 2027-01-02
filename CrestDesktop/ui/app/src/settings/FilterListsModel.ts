import {
    type BlockingSiteList,
    type BlockingSiteSettings,
    type CheckCustomFilterList,
    type CustomFilterListCheck,
    type FilterList,
    type FilterListGroup,
    type FilterLists,
    type FilterListState,
    SetFilterList,
    SettingsLabel,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { SettingsSender } from "./SettingsIntent";

// #region Types

export interface FilterSettingsSource {
    readonly core: SettingsSender;
    filterLists(): FilterLists | null;
    listID(): string;
    checkList(question: CheckCustomFilterList): Promise<CustomFilterListCheck>;
    sites(question: () => BlockingSiteSettings): { readonly current: BlockingSiteList | null };
    readonly updating?: boolean;
    checkUpdates?(): Promise<void> | undefined;
}

// #endregion

/**
 * The built-in filter lists by group, as the Mac's
 * BrowserFilterListsSettingsSection presents them.
 */
export class FilterListsModel {
    // #region Variables

    public readonly session: FilterSettingsSource;

    /** Subtitle shown under an active list whose last update failed. */
    public readonly failureNote = SettingsLabel.filterListUpdateFailed.text;

    // #endregion

    // #region Constructors

    /** Creates the built-in filter lists model for `session`. */
    public constructor(session: FilterSettingsSource) {
        this.session = session;
    }

    // #endregion

    // #region Actions - Reading

    /** The built-in filter lists belonging to `group`, in core order. */
    public statesIn(group: FilterListGroup): readonly FilterListState[] {
        return (this.session.filterLists()?.lists ?? []).filter((state) => state.list.group === group);
    }

    /** The failure note under `state`, or undefined when it is off or healthy. */
    public noteFor(state: FilterListState): string | undefined {
        return state.isOn && state.isFailing ? this.failureNote : undefined;
    }

    // #endregion

    // #region Actions - Editing

    /** Turns built-in `list` on or off. */
    public toggle(list: FilterList, isOn: boolean): void {
        void this.session.core.send(SetFilterList({ list, isOn })).catch((error: unknown) => {
            if (!(error instanceof CoreRejection)) throw error;
        });
    }

    // #endregion
}
