import {
    type BlockingSiteList,
    type BlockingSiteSettings,
    type CheckCustomFilterList,
    type CustomFilterListCheck,
    type FilterLists,
    PageMessageName,
    readBlockingSiteList,
    readCustomFilterListCheck,
    readFiltersPageSnapshot,
    type WireReader,
    WireWriter,
    writeBlockingSiteSettings,
    writeCheckCustomFilterList,
} from "@crest/contracts";

import { FilterListsModel, type FilterSettingsSource } from "../settings/FilterListsModel";
import type { PageConnection } from "./PageConnection";

/** The Mac sends the current core answer whenever a list, a site or this document's search changes. */
export class AdBlockingPage implements FilterSettingsSource {
    // #region Variables

    public readonly core: PageConnection;
    private lists = $state.raw<FilterLists | null>(null);
    public current = $state.raw<BlockingSiteList | null>(null);
    private nextID = "";
    private searchRevision = 0;
    public updating = $state(false);
    public readonly controls = new FilterListsModel(this);

    // #endregion

    // #region Constructors

    public constructor(page: PageConnection) {
        this.core = page;
    }

    // #endregion

    // #region Actions - Reading

    public read(reader: WireReader, id: string): void {
        this.nextID = id;
        this.searchRevision++;
        const snapshot = readFiltersPageSnapshot(reader);
        this.lists = snapshot.lists;
        this.current = snapshot.sites;
        this.updating = snapshot.updating;
    }

    public filterLists(): FilterLists | null {
        return this.lists;
    }

    public listID(): string {
        return this.nextID;
    }

    public async checkList(question: CheckCustomFilterList): Promise<CustomFilterListCheck> {
        const writer = new WireWriter();
        writeCheckCustomFilterList(writer, question);
        return this.core.exchange(PageMessageName.query, writer, readCustomFilterListCheck);
    }

    public sites(question: () => BlockingSiteSettings): this {
        $effect(() => {
            const search = question();
            void this.find(search);
        });
        return this;
    }

    /** A search returns only matching sites, without round-tripping all the person's filter rules. */
    private async find(question: BlockingSiteSettings): Promise<void> {
        const revision = ++this.searchRevision;
        const writer = new WireWriter();
        writeBlockingSiteSettings(writer, question);
        const answer = await this.core.exchange(PageMessageName.preview, writer, readBlockingSiteList);
        if (revision === this.searchRevision) this.current = answer;
    }

    // #endregion
}
