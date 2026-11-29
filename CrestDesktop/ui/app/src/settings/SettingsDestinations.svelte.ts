import {
    type PaletteSettingsPage,
    SettingsCatalog,
    type SettingsDestination,
    type SettingsSpaceTab,
} from "@crest/contracts";

import type { Session } from "../boot";
import { CoreAnswer } from "../core/CoreAnswer.svelte";
import type { SettingsSearch } from "./SettingsSearch";

/**
 * The pages of Settings this device offers now, as the core's
 * `SettingsCatalog` answers them, filtered by the platform and what its
 * engines offer: the sidebar's pages before the Spaces and after them, each
 * Space's tabs, and the pages the palette finds, as the Mac's platform
 * catalog lists them.
 */
export class SettingsDestinations {
    // #region Variables

    private readonly answer: CoreAnswer<SettingsCatalog>;

    /** Each Space page's tabs, in tab-bar order. */
    public get spaceTabs(): readonly SettingsSpaceTab[] {
        return this.answer.current?.spaceTabs ?? [];
    }

    /** Every page as the palette's Settings Pages finds it: by its name, title and the words that find it. */
    public get palettePages(): readonly PaletteSettingsPage[] {
        return (this.answer.current?.offered ?? []).map((destination) => ({
            name: destination.name,
            title: destination.title,
            terms: `${destination.subtitle} ${destination.searchTerms}`,
        }));
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.answer = new CoreAnswer(session, () => SettingsCatalog());
    }

    // #endregion

    // #region Actions - Sidebar

    /** The sidebar's pages before the Spaces that `search` finds, in the Mac's order. */
    public leading(search: SettingsSearch): readonly SettingsDestination[] {
        return (this.answer.current?.leading ?? []).filter((destination) => search.finds(destination));
    }

    /** The sidebar's pages after the Spaces that `search` finds, in the Mac's order. */
    public trailing(search: SettingsSearch): readonly SettingsDestination[] {
        return (this.answer.current?.trailing ?? []).filter((destination) => search.finds(destination));
    }

    /** Whether this device offers `destination` now. */
    public offers(destination: SettingsDestination): boolean {
        return this.answer.current?.offered.includes(destination) ?? false;
    }

    // #endregion
}
