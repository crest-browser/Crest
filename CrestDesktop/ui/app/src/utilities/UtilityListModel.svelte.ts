import { untrack } from "svelte";

import {
    type SpaceState,
    type UtilityFilter,
    UtilityLabel,
    UtilityList,
    type UtilityListAnswer,
    UtilitySurface,
} from "@crest/contracts";

import type { Session } from "../boot";
import { CoreAnswer } from "../core/CoreAnswer.svelte";
import { KeyboardKey } from "../core/KeyboardKey";
import type { Downloads } from "../Downloads.svelte";
import { type MenuEntry, showContextMenu } from "../menus";
import { useCoreVersion } from "../use-core";
import { UtilityAnswerView } from "./UtilityAnswerView";
import type { UtilityPresentation } from "./UtilityPresentation.svelte";
import { UtilityRowView } from "./UtilityRowView";
import type { UtilityView } from "./UtilityView";

/**
 * One Space's utility list in its sidebar page, matching the Mac's
 * `BrowserSidebarUtilityCoordinator`: it asks the core's `UtilityList` for the
 * window's open list, search and filter, waits out typing before it searches,
 * asks again each minute so the time sections move on, acknowledges the
 * Space's downloads while Downloads shows them, and offers its filter menu.
 */
export class UtilityListModel {
    // #region Static Variables

    private static readonly searchDebounceMs = 60;
    private static readonly clockRefreshMs = 60_000;

    // #endregion

    // #region Variables

    /** The components that draw the list's rows. */
    public readonly rows: UtilityRowView;
    private readonly session: Session;
    private readonly presentation: UtilityPresentation;
    private readonly space: SpaceState;
    private readonly downloads: Downloads | null;
    private readonly clearHistory: () => void;
    private readonly answers: UtilityAnswerView;
    private readonly answer: CoreAnswer<UtilityList>;
    /** The list this one opened as, which it keeps showing while it closes. */
    private readonly opened: UtilitySurface;
    private debouncedSearch = $state("");

    /** The list shown. */
    public get surface(): UtilitySurface {
        return this.presentation.surface ?? this.opened;
    }

    /** What the list draws below its toolbar, once the core answered for the list shown. */
    public readonly body = $derived.by((): UtilityView | null => {
        const answer = this.currentAnswer;
        return answer !== null ? this.answers.of(answer) : null;
    });

    /** The filter the core applied, which it may have reset for this list. */
    public get activeFilter(): UtilityFilter {
        return this.currentAnswer?.filter ?? this.presentation.filter;
    }

    /** The search field's clear button's label. */
    public get clearSearchLabel(): string {
        return UtilityLabel.clearSearch.text;
    }

    /** The core's latest answer, while it is for the list shown. */
    private get currentAnswer(): UtilityListAnswer | null {
        const latest = this.answer.current;
        return latest !== null && latest.surface === this.surface ? latest : null;
    }

    // #endregion

    // #region Constructors

    /** The list of `space` for `presentation`'s open list; `clearHistory` asks before the Space's history goes. */
    public constructor(
        session: Session,
        presentation: UtilityPresentation,
        space: SpaceState,
        downloads: Downloads | null,
        clearHistory: () => void,
    ) {
        this.session = session;
        this.presentation = presentation;
        this.space = space;
        this.downloads = downloads;
        this.clearHistory = clearHistory;
        this.opened = presentation.surface ?? UtilitySurface.archive;
        this.rows = new UtilityRowView(session, space, downloads);
        this.answers = new UtilityAnswerView(this);
        this.answer = new CoreAnswer(session, () => this.question());
        $effect(() => this.debounceSearch());
        $effect(() => this.tickClock());
        $effect(() => this.acknowledgeDownloads());
    }

    // #endregion

    // #region Actions - Toolbar

    /** Escape clears a search before anything else hears it. */
    public handleSearchKeydown(event: KeyboardEvent): void {
        if (!KeyboardKey.escape.matches(event) || !this.presentation.hasSearchText) return;
        event.preventDefault();
        this.presentation.clearSearch();
    }

    /** Offers the list's filters below `button`, and Clear History where the list has it. */
    public openFilterMenu(button: HTMLButtonElement): void {
        const bounds = button.getBoundingClientRect();
        const surface = this.surface;
        const active = this.activeFilter;
        const entries: MenuEntry[] = surface.filters.map((option) => ({
            title: option.title,
            icon: option.symbol,
            checked: option === active,
            run: () => this.presentation.filterBy(option),
        }));
        if (surface.clearActionTitle !== null && surface.clearActionSymbol !== null) {
            entries.push("separator", {
                title: surface.clearActionTitle,
                icon: surface.clearActionSymbol,
                run: this.clearHistory,
            });
        }
        void showContextMenu({ clientX: bounds.left, clientY: bounds.bottom }, entries);
    }

    // #endregion

    // #region Actions - Dismissal

    /** A click on the list's own blank space, not on a row, puts the list away. */
    public dismissIfBlank(event: MouseEvent): void {
        if (event.target === event.currentTarget) this.presentation.dismiss();
    }

    // #endregion

    // #region Actions - Asking

    private question(): UtilityList | null {
        const surface = this.presentation.surface;
        if (surface === null) return null;
        const now = new Date();
        const localMidnight = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        return UtilityList({
            workspaceId: this.session.workspaceId,
            spaceId: this.space.id,
            surface,
            filter: this.presentation.filter,
            searchText: this.debouncedSearch,
            now,
            localMidnight,
            utcOffsetMinutes: -now.getTimezoneOffset(),
        });
    }

    private debounceSearch(): (() => void) | undefined {
        const text = this.presentation.searchText;
        if (text.length === 0) {
            this.debouncedSearch = text;
            return undefined;
        }
        const timer = setTimeout(() => {
            this.debouncedSearch = text;
        }, UtilityListModel.searchDebounceMs);
        return () => clearTimeout(timer);
    }

    private tickClock(): () => void {
        const timer = setInterval(() => {
            this.answer.refresh();
        }, UtilityListModel.clockRefreshMs);
        return () => clearInterval(timer);
    }

    private acknowledgeDownloads(): void {
        useCoreVersion(this.session);
        const surface = this.presentation.surface;
        const downloads = this.downloads;
        const profileId = this.space.profileId;
        untrack(() => {
            if (surface !== UtilitySurface.downloads || downloads === null) return;
            if (downloads.of(profileId).some((download) => !download.isAcknowledged)) {
                downloads.acknowledge(profileId);
            }
        });
    }

    // #endregion
}
