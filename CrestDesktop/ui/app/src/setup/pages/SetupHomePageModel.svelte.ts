import { ChooseDefaultSearch, type FilterLists, type SearchCatalogChanged } from "@crest/contracts";

import type { Session } from "../../Session";
import { DefaultBrowserCheck, type DefaultBrowserStatus } from "../../settings/DefaultBrowserCheck.svelte";
import type { SettingsSender } from "../../settings/SettingsIntent";

// #region Types

export interface HomeChoices {
    readonly core: SettingsSender;
    readonly check: DefaultBrowserStatus;
    readonly catalog: Pick<SearchCatalogChanged, "default" | "defaultChoices"> | null;
    readonly lists: Pick<FilterLists, "level" | "isCustomized"> | null;
}

// #endregion

/** Setup's last step uses the same choices and edits as Settings. */
export class SetupHomePageModel {
    // #region Variables

    public readonly core: SettingsSender;
    public readonly check: DefaultBrowserStatus;
    public readonly catalog: HomeChoices["catalog"];
    public readonly lists: HomeChoices["lists"];

    // #endregion

    // #region Constructors

    public constructor(source: HomeChoices) {
        this.core = source.core;
        this.check = source.check;
        this.catalog = $derived(source.catalog);
        this.lists = $derived(source.lists);
    }

    // #endregion

    // #region Actions - Opening

    public static inWindow(session: Session): SetupHomePageModel {
        return new SetupHomePageModel({
            core: session.core,
            check: DefaultBrowserCheck.of(session),
            get catalog() {
                return session.searchCatalog();
            },
            get lists() {
                return session.filterLists();
            },
        });
    }

    // #endregion

    // #region Actions - Search

    public chooseSearch(name: string): void {
        void this.core.send(ChooseDefaultSearch({ providerName: name })).catch(() => undefined);
    }

    // #endregion
}
