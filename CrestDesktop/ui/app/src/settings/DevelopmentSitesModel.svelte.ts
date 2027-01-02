import { SetDevelopmentSite, SettingsLabel, TextFormat } from "@crest/contracts";

import { KeyboardKey } from "../core/KeyboardKey";
import type { SettingsPageModel } from "./SettingsPageModel";

/**
 * The sites a person names as their own development work, and the field that
 * adds another (`SettingsSurface.developmentSites`). The core keeps the list
 * and decides what text names a site.
 */
export class DevelopmentSitesModel {
    // #region Static Variables

    private static readonly textFormat = TextFormat.shared;

    // #endregion

    // #region Variables

    private readonly page: SettingsPageModel;

    /** Example site shown in the empty field. */
    public readonly placeholder = "dev.example.com";

    /** Accessibility label for the site field. */
    public readonly addressLabel = SettingsLabel.developmentSiteAddress.text;

    /** Button title for listing the entered site. */
    public readonly addTitle = SettingsLabel.addDevelopmentSite.text;

    /** The site typed into the field. */
    public address = $state("");

    /** Why the last site was not added, or null when clear. */
    public addError = $state<string | null>(null);

    /** The listed sites, in the core's order. */
    public get hosts(): readonly string[] {
        return this.page.content?.developmentSites?.hosts ?? [];
    }

    /** Whether the field holds anything to add. */
    public get canAdd(): boolean {
        return this.address.trim().length > 0;
    }

    // #endregion

    // #region Constructors

    /** Creates the model for the Settings page that lists the sites. */
    public constructor(page: SettingsPageModel) {
        this.page = page;
    }

    // #endregion

    // #region Actions - Reading

    /** Accessibility label and tooltip for taking `host` off the list. */
    public removeLabel(host: string): string {
        return DevelopmentSitesModel.textFormat.format(SettingsLabel.removeDevelopmentSite.text, [host]);
    }

    // #endregion

    // #region Actions - Editing

    /** Updates the site typed in the field. */
    public setAddress(value: string): void {
        this.address = value;
    }

    /** Adds the site when the person presses Enter. */
    public onKeyDown(event: KeyboardEvent): void {
        if (KeyboardKey.enter.matches(event)) void this.add();
    }

    /** Lists the entered site, or says why the core refused it. */
    public async add(): Promise<void> {
        const host = this.address.trim();
        if (!host) return;
        const listed = await this.list(host, true);
        this.addError = listed ? null : SettingsLabel.enterSiteAddress.text;
        // A site typed while the core answered stays in the field.
        if (listed && this.address.trim() === host) this.address = "";
    }

    /** Takes `host` off the list. */
    public remove(host: string): void {
        void this.list(host, false);
    }

    private list(host: string, isListed: boolean): Promise<boolean> {
        const sites = this.page.content?.developmentSites;
        if (!sites) return Promise.resolve(false);
        return this.page.commits.request(SetDevelopmentSite({ workspaceId: sites.workspaceId, host, isListed }));
    }

    // #endregion
}
