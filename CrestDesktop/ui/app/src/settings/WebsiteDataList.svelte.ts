import { untrack } from "svelte";

import {
    BrowsingDataCategory,
    DeleteSiteData,
    type Intent,
    ReadWebsiteData,
    SettingsLabel,
    type StoredSite,
    TextFormat,
    WebsiteDataMenu,
    WebsiteDataRemoval,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import { SiteDataAnswers } from "../shell/SiteDataAnswers";
import type { SpaceSettingsCommits } from "./SpaceSettingsCommits.svelte";

// #region Types

/** One listing of a profile's sites: the sites, sorted by name, or null until it ends, and whether every engine listed its own. */
interface WebsiteDataListing {
    readonly sites: readonly StoredSite[] | null;
    readonly complete: boolean;
}

// #endregion

/**
 * The sites that keep data in a Space's profile (`SettingsSurface.websiteData`),
 * as the Mac's BrowserSpaceBrowsingData and BrowserWebsiteDataSection hold and
 * show them: listed when the surface shows and again whenever a deletion
 * ends, found by the person's words, removed one at a time, or all at once
 * after the question the core asks (`WebsiteDataRemoval`), and what a
 * removal or a listing left out, all in the core's words.
 */
export class WebsiteDataList {
    // #region Static Variables

    private static readonly textFormat = TextFormat.shared;

    /** What a site's Remove clears: what each site keeps. */
    private static readonly bySite = BrowsingDataCategory.all.filter((category) => category.clearsBySite);

    // #endregion

    // #region Variables

    private readonly owner: SpaceSettingsCommits;
    private readonly menus: CoreMenuPresenter;
    private listing = $state.raw<WebsiteDataListing | null>(null);
    private removing = $state(false);
    private failed = $state(false);
    private latest = "";

    /** How many deletions have ended, which changes only when one ends, so following it reads no other change. */
    private readonly deletionsEnded = $derived.by(() => this.owner.session.deletionsEnded());

    /** The words that find a site, which the field holds. */
    public query = $state("");

    /** The field's placeholder and accessible name. */
    public readonly searchTitle = SettingsLabel.searchWebsites.text;
    public readonly removeTitle = SettingsLabel.remove.text;
    public readonly removeAllTitle = SettingsLabel.removeAllEllipsis.text;
    public readonly failureText = SettingsLabel.websiteDataNotAllRemoved.text;
    public readonly missingText = SettingsLabel.someSitesMissing.text;
    public readonly emptyText = SettingsLabel.noWebsiteData.text;
    public readonly loadingName = SettingsLabel.loading.text;

    /** The Space's sites, sorted by name, or null until the listing of its profile ends. */
    public get sites(): readonly StoredSite[] | null {
        return this.listing?.sites ?? null;
    }

    /** Whether the listing ended. */
    public get isListed(): boolean {
        return this.sites !== null;
    }

    /** Whether every engine listed its own sites; one that could not may hide some. */
    public get isComplete(): boolean {
        return this.listing?.complete ?? true;
    }

    /** Whether the Space keeps no data and every engine said so. */
    public get isEmpty(): boolean {
        return this.sites?.length === 0 && this.isComplete;
    }

    /** Whether the field and the sites show: some site keeps data. */
    public get hasSites(): boolean {
        return (this.sites?.length ?? 0) > 0;
    }

    /** The sites the person's words find, every site while there are none. */
    public get matching(): readonly StoredSite[] {
        const wanted = this.query.trim().toLowerCase();
        return (this.sites ?? []).filter((site) => !wanted || site.site.toLowerCase().includes(wanted));
    }

    /** Whether a removal runs now, during which nothing more is removed. */
    public get isRemoving(): boolean {
        return this.removing;
    }

    /** Whether the last removal left something an engine could not clear. */
    public get removalFailed(): boolean {
        return this.failed;
    }

    /** Whether the Space's profile keeps its data only in memory, as a private window's does. */
    private get ephemeral(): boolean {
        return this.owner.session.state.workspaces.get(this.owner.session.workspaceId)?.kind.isPrivate ?? false;
    }

    // #endregion

    // #region Constructors

    public constructor(owner: SpaceSettingsCommits, menus: CoreMenuPresenter) {
        this.owner = owner;
        this.menus = menus;
        $effect(() => {
            void this.deletionsEnded;
            untrack(() => this.read());
        });
    }

    // #endregion

    // #region Actions - Listing

    /** Asks every engine for the sites of the Space's profile; only the newest listing lands. */
    public read(): void {
        if (!this.owner.isCurrent) return;
        const profileId = this.owner.profileId;
        const requestId = crypto.randomUUID();
        this.latest = requestId;
        this.owner.session.core
            .send(ReadWebsiteData({ requestId, profileId, ephemeral: this.ephemeral, host: null }))
            .then(() => new SiteDataAnswers(this.owner.session.core).websiteData(requestId))
            .then(
                (found) => {
                    if (!this.owner.isCurrent || this.latest !== requestId) return;
                    const previous = this.listing?.sites;
                    const sites = found?.sites.toSorted((left, right) => left.site.localeCompare(right.site));
                    this.listing = { sites: sites ?? previous ?? [], complete: found?.complete ?? false };
                },
                (error: unknown) => {
                    if (!this.owner.isCurrent || this.latest !== requestId) return;
                    if (!(error instanceof CoreRejection)) throw error;
                    this.listing = { sites: [], complete: false };
                },
            );
    }

    /** What `site` keeps, as a list in the person's language, as the Mac's row lists it. */
    public kinds(site: StoredSite): string {
        return new Intl.ListFormat(navigator.language, { type: "conjunction" }).format(
            site.kinds.map((kind) => kind.title),
        );
    }

    /** The accessible name of `site`'s Remove. */
    public removeName(site: StoredSite): string {
        return WebsiteDataList.textFormat.format(SettingsLabel.removeDataForSite.text, [site.site]);
    }

    /** Opens the core's menu of `site` where the person asked for it. */
    public openMenu(site: StoredSite, event: MouseEvent): void {
        if (!this.owner.isCurrent) return;
        const profileId = this.owner.profileId;
        this.menus.openAt(
            event,
            WebsiteDataMenu({ profileId, ephemeral: this.ephemeral, site: site.site }),
            this.owner,
        );
    }

    // #endregion

    // #region Actions - Removing

    /** Removes what `site` keeps. */
    public remove(site: StoredSite): void {
        const requestId = crypto.randomUUID();
        this.removeWith(
            DeleteSiteData({
                requestId,
                profileId: this.owner.profileId,
                ephemeral: this.ephemeral,
                hosts: [site.site],
                categories: WebsiteDataList.bySite,
            }),
            requestId,
        );
    }

    /** Asks the core the question Remove All asks first, and asks it on the window's question sheet. */
    public async askRemoveAll(): Promise<void> {
        const requestId = crypto.randomUUID();
        const question = WebsiteDataRemoval({
            workspaceId: this.owner.session.workspaceId,
            spaceId: this.owner.spaceId,
            requestId,
        });
        await this.owner.askRemoval(question, (intent) => this.removeWith(intent, requestId));
    }

    /** Sends a removal `requestId` names, and says whether it left anything. */
    private removeWith(intent: Intent, requestId: string): void {
        if (!this.owner.isCurrent || this.removing) return;
        this.removing = true;
        void this.owner.session.core
            .send(intent)
            .then(
                () => new SiteDataAnswers(this.owner.session.core).deletion(requestId),
                () => false,
            )
            .then((deleted) => {
                this.failed = !deleted;
                this.removing = false;
            });
    }

    // #endregion
}
