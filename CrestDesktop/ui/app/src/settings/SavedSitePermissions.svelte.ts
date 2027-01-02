import {
    AdoptSitePermissions,
    SettingsLabel,
    SitePermissionRecordMenu,
    type SitePermissionRecordState,
    TextFormat,
} from "@crest/contracts";

import type { Session } from "../Session";
import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import type { SpaceSettingsCommits } from "./SpaceSettingsCommits.svelte";

/**
 * The choices a Space saved for sites (`SettingsSurface.savedSitePermissions`),
 * as the Mac's BrowserSavedSitePermissionSection lists them: each record with
 * what it covers, in the core's words, and the core's menu that allows,
 * blocks or forgets it, or that the Space saved none. The records reach the
 * read model once a window asks the core to publish them, which the first
 * page of Settings does.
 */
export class SavedSitePermissions {
    // #region Static Variables

    private static readonly textFormat = TextFormat.shared;

    /** Whether a window of this session asked the core to publish the saved choices, which it then keeps doing. */
    private static asked = false;

    // #endregion

    // #region Variables

    public readonly openMenu: (record: SitePermissionRecordState, button: HTMLElement) => void;
    private readonly choices: () => readonly SitePermissionRecordState[];

    /** What shows where the Space saved no choice. */
    public readonly emptyNotice = SettingsLabel.noSavedPermissions.text;

    /** The choices the Space saved, as the core publishes them, in the core's order. */
    public readonly records = $derived.by(() => this.choices());

    // #endregion

    // #region Constructors

    public constructor(
        choices: () => readonly SitePermissionRecordState[],
        openMenu: SavedSitePermissions["openMenu"],
    ) {
        this.choices = choices;
        this.openMenu = openMenu;
    }

    // #endregion

    // #region Actions - Presentation

    /** A menu cannot outlive its Space assignment or a replacement of the displayed record. */
    public static inWindow(owner: SpaceSettingsCommits, menus: CoreMenuPresenter): SavedSitePermissions {
        const { session, spaceId } = owner;
        SavedSitePermissions.adopt(session);
        const records = (): readonly SitePermissionRecordState[] => session.sitePermissions().get(spaceId) ?? [];
        return new SavedSitePermissions(records, (record, button) =>
            menus.openBelow(button, SitePermissionRecordMenu({ spaceId, recordId: record.id }), 0, {
                get isCurrent() {
                    return owner.isCurrent && records().includes(record);
                },
            }),
        );
    }

    // #endregion

    // #region Actions - Records

    /** What `record` covers: its capability, and the one way of it the record names, where it names one. */
    public coverage(record: SitePermissionRecordState): string {
        return record.detail
            ? SavedSitePermissions.textFormat.format(SettingsLabel.permissionWithDetail.text, [
                  record.permission.title,
                  record.detail,
              ])
            : record.permission.title;
    }

    /** The accessible name of `record`'s menu, naming what it covers and the site. */
    public menuName(record: SitePermissionRecordState): string {
        return SavedSitePermissions.textFormat.format(SettingsLabel.permissionForSite.text, [
            this.coverage(record),
            record.siteName,
        ]);
    }

    /** Asks the core, once in this session, to publish every Space's saved choices; a refused request is asked again. */
    private static adopt(session: Session): void {
        if (SavedSitePermissions.asked) return;
        SavedSitePermissions.asked = true;
        void session.core.send(AdoptSitePermissions({ records: null })).catch(() => {
            SavedSitePermissions.asked = false;
        });
    }

    // #endregion
}
