import { type BlockingSiteRow, BlockingSiteSettings, SettingsLabel, TextFormat } from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import { CoreAnswer } from "../core/CoreAnswer.svelte";
import type { Session } from "../Session";

export class BlockingSitesModel {
    // #region Variables

    private readonly session: Session;
    private readonly sites: CoreAnswer<BlockingSiteSettings>;
    public readonly searchPlaceholder = SettingsLabel.searchSites.text;
    public query = $state("");

    public get emptyNotice(): string | null {
        const sites = this.sites.current;
        if (!sites || sites.matches.length) return null;
        return sites.isSearchable ? SettingsLabel.noSitesFound.text : SettingsLabel.noBlockingSites.text;
    }

    public get isSearchable(): boolean {
        return this.sites.current?.isSearchable ?? false;
    }

    public get matches(): readonly BlockingSiteRow[] {
        return this.sites.current?.matches ?? [];
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
        this.sites = new CoreAnswer(session, () => BlockingSiteSettings({ search: this.query }));
    }

    // #endregion

    // #region Actions - Editing

    public turnOnLabel(site: BlockingSiteRow): string {
        return TextFormat.shared.format(SettingsLabel.turnOnBlockingForSite.text, [site.name]);
    }

    public turnOnBlocking(site: BlockingSiteRow): void {
        void this.session.core.send(site.turnOn).catch((error: unknown) => {
            if (!(error instanceof CoreRejection)) throw error;
        });
    }

    // #endregion
}
