import type {
    SettingsCommit,
    SettingsDestination,
    SettingsPageContentAnswer,
    SettingsSpaceTab,
} from "@crest/contracts";

import type { MenuLayer } from "../shell/ContextMenu/MenuLayer.svelte";
import type { SettingsCommits } from "./SettingsCommits";
import type { SettingsControlViews } from "./SettingsControlViews";
import type { SettingsSurfaceViews } from "./SettingsSurfaceViews";

// #region Types

/** The form reads only the active page. Its host owns navigation and edits. */
export interface SettingsPageModel {
    readonly content: SettingsPageContentAnswer | null;
    readonly controls: SettingsControlViews;
    readonly surfaces: Pick<SettingsSurfaceViews, "of">;
    readonly menus: MenuLayer;
    readonly commits: Pick<SettingsCommits, "setNumber">;
    commit(change: SettingsCommit): void;
    open?(destination: SettingsDestination): void;
    openSpace?(spaceId: string, tab: SettingsSpaceTab): void;
}

// #endregion
