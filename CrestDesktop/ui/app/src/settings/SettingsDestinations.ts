import {
    SettingsCatalog,
    type SettingsDestination,
    type SettingsPath,
    type SettingsSpaceTab,
    type SettingsWindowRow,
} from "@crest/contracts";
import type { CrestCore } from "@crest/core-client";

import { AnswerRefreshCheck } from "../core/AnswerRefreshCheck";
import { HeldAnswer } from "../core/HeldAnswer.svelte";
import type { SettingsSearch } from "./SettingsSearch";

/**
 * The pages of Settings this device offers now, as the core's
 * `SettingsCatalog` answers them, filtered by the platform and what its
 * engines offer: the sidebar's pages before the Spaces and after them, each
 * Space's tabs, as the Mac's platform
 * catalog lists them. The window holds the one catalog for its session, asked
 * before Settings first paints (`HeldAnswer`), so Settings' sidebar and each Space
 * page's tabs are whole from their first
 * frame, and none of them asks again.
 */
export class SettingsDestinations {
    // #region Variables

    private answer: HeldAnswer<SettingsCatalog> | null = null;

    /** Settles when the first catalog is ready to draw. */
    public readonly ready: Promise<void>;

    private get held(): HeldAnswer<SettingsCatalog> {
        if (!this.answer) throw new Error("The Settings catalog is still pending.");
        return this.answer;
    }

    /** The catalog is also the route map for deep links and capability changes. */
    public get home(): SettingsDestination {
        return this.held.current.home;
    }

    public get spaceHome(): SettingsSpaceTab {
        return this.held.current.spaceHome;
    }

    /** Each Space page's tabs, in tab-bar order. */
    public get spaceTabs(): readonly SettingsSpaceTab[] {
        return this.held.current.spaceTabs;
    }

    // #endregion

    // #region Constructors

    /** Starts asking for the session catalog and keeps the answer for its first reader. */
    public constructor(core: CrestCore, development: boolean) {
        this.ready = HeldAnswer.ask(core, SettingsCatalog(), new AnswerRefreshCheck(core, development)).then(
            (answer) => {
                this.answer = answer;
            },
        );
    }

    // #endregion

    // #region Actions - Sidebar

    public path(page: SettingsDestination): SettingsPath {
        const path = this.held.current.paths.find((candidate) => candidate.requested === page);
        if (!path) throw new Error("The Settings catalog is missing a page.");
        return path;
    }

    /** The sidebar's pages before the Spaces that `search` finds, in the Mac's order. */
    public leading(search: SettingsSearch): readonly SettingsDestination[] {
        return this.held.current.leading
            .filter((row) => row.searchIn.some((destination) => search.finds(destination)))
            .map((row) => row.destination);
    }

    /** The sidebar's pages after the Spaces that `search` finds, in the Mac's order. */
    public trailing(search: SettingsSearch): readonly SettingsDestination[] {
        return this.held.current.trailing
            .filter((row) => row.searchIn.some((destination) => search.finds(destination)))
            .map((row) => row.destination);
    }

    /** The command rows the window offers between the two groups. */
    public overWindow(search: SettingsSearch): readonly SettingsWindowRow[] {
        return this.held.current.overWindow.filter(
            (row) =>
                search.findsCommand(row.command, row.title) ||
                (row.destination !== null && search.finds(row.destination)),
        );
    }

    /** Whether this device offers `destination` now. */
    public offers(destination: SettingsDestination): boolean {
        return this.held.current.offered.includes(destination);
    }

    // #endregion
}
