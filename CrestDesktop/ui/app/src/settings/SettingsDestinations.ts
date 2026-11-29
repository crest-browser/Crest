import {
    type PaletteSettingsPage,
    SettingsCatalog,
    type SettingsDestination,
    type SettingsSpaceTab,
} from "@crest/contracts";
import type { CrestCore } from "@crest/core-client";

import { AnswerRefreshCheck } from "../core/AnswerRefreshCheck";
import { HeldAnswer } from "../core/HeldAnswer.svelte";
import type { SettingsSearch } from "./SettingsSearch";

/**
 * The pages of Settings this device offers now, as the core's
 * `SettingsCatalog` answers them, filtered by the platform and what its
 * engines offer: the sidebar's pages before the Spaces and after them, each
 * Space's tabs, and the pages the palette finds, as the Mac's platform
 * catalog lists them. The window holds the one catalog for its session, asked
 * before it first paints (`HeldAnswer`), so Settings' sidebar, each Space
 * page's tabs and the palette's Settings Pages are whole from their first
 * frame, and none of them asks again.
 */
export class SettingsDestinations {
    // #region Variables

    private readonly answer: HeldAnswer<SettingsCatalog>;

    /** Each Space page's tabs, in tab-bar order. */
    public get spaceTabs(): readonly SettingsSpaceTab[] {
        return this.answer.current.spaceTabs;
    }

    /** Every page as the palette's Settings Pages finds it: by its name, title and the words that find it. */
    public get palettePages(): readonly PaletteSettingsPage[] {
        return this.answer.current.offered.map((destination) => ({
            name: destination.name,
            title: destination.title,
            terms: `${destination.subtitle} ${destination.searchTerms}`,
        }));
    }

    // #endregion

    // #region Constructors

    private constructor(answer: HeldAnswer<SettingsCatalog>) {
        this.answer = answer;
    }

    // #endregion

    // #region Actions - Asking

    /** The catalog `core` answers now, held for the session; `development` checks its refreshes. */
    public static async ask(core: CrestCore, development: boolean): Promise<SettingsDestinations> {
        return new SettingsDestinations(
            await HeldAnswer.ask(core, SettingsCatalog(), new AnswerRefreshCheck(core, development)),
        );
    }

    // #endregion

    // #region Actions - Sidebar

    /** The sidebar's pages before the Spaces that `search` finds, in the Mac's order. */
    public leading(search: SettingsSearch): readonly SettingsDestination[] {
        return this.answer.current.leading.filter((destination) => search.finds(destination));
    }

    /** The sidebar's pages after the Spaces that `search` finds, in the Mac's order. */
    public trailing(search: SettingsSearch): readonly SettingsDestination[] {
        return this.answer.current.trailing.filter((destination) => search.finds(destination));
    }

    /** Whether this device offers `destination` now. */
    public offers(destination: SettingsDestination): boolean {
        return this.answer.current.offered.includes(destination);
    }

    // #endregion
}
