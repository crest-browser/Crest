import {
    type BlockingSiteList,
    type BlockingSiteSettings,
    type CheckCustomFilterList,
    type CustomFilterListCheck,
    type FilterLists,
    readBlockingSiteList,
    readCustomFilterListCheck,
    readFilterLists,
    type WireReader,
    WireWriter,
    writeBlockingSiteSettings,
    writeCheckCustomFilterList,
} from "@crest/contracts";

import { FilterListsModel, type FilterSettingsSource } from "../settings/FilterListsModel";
import type { SettingsSender } from "../settings/SettingsIntent";

/** The Mac sends the current core answer whenever a list, a site or this document's search changes. */
export class AdBlockingPage implements FilterSettingsSource {
    // #region Variables

    public readonly core: SettingsSender;
    private readonly check: (writer: WireWriter) => Promise<WireReader>;
    private readonly search: (writer: WireWriter) => Promise<WireReader>;
    private lists = $state.raw<FilterLists | null>(null);
    public current = $state.raw<BlockingSiteList | null>(null);
    private nextID = "";
    private searchRevision = 0;
    public updating = $state(false);
    public readonly controls = new FilterListsModel(this);

    // #endregion

    // #region Constructors

    public constructor(
        core: SettingsSender,
        check: (writer: WireWriter) => Promise<WireReader>,
        search: (writer: WireWriter) => Promise<WireReader>,
    ) {
        this.core = core;
        this.check = check;
        this.search = search;
    }

    // #endregion

    // #region Actions - Reading

    public read(reader: WireReader, id: string): void {
        this.nextID = id;
        this.searchRevision++;
        this.lists = readFilterLists(reader);
        this.current = readBlockingSiteList(reader);
        this.updating = reader.readBool();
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
        const reader = await this.check(writer);
        const answer = readCustomFilterListCheck(reader);
        reader.ensureEnd();
        return answer;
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
        const reader = await this.search(writer);
        const answer = readBlockingSiteList(reader);
        reader.ensureEnd();
        if (revision === this.searchRevision) this.current = answer;
    }

    // #endregion
}
