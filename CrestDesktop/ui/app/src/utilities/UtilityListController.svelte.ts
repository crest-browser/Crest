import { untrack } from "svelte";

import {
    type ArchivedTabState,
    RestoreArchivedTab,
    type SpaceState,
    type UtilityEmptyState,
    type UtilityFilter,
    UtilityList,
    type UtilityListAnswer,
    UtilityListAnswerTexts,
    type UtilityListSection,
    UtilitySurface,
} from "@crest/contracts";

import type { Session } from "../boot";
import { CoreAnswer } from "../core/CoreAnswer.svelte";
import { KeyboardKey } from "../core/KeyboardKey";
import type { Downloads } from "../Downloads.svelte";
import { type MenuEntry, showContextMenu } from "../menus";
import { useCoreVersion } from "../use-core";

/**
 * Coordinates one Space's utility list in the sidebar, matching the Mac's
 * `BrowserSidebarUtilityCoordinator`: asks the core's `UtilityList` query on
 * reactive inputs, debounces search typing, refreshes on the minute for time
 * sections, acknowledges downloads when shown, and owns toolbar actions.
 */
export class UtilityListController {
    // #region Static Variables

    private static readonly searchDebounceMs = 60;
    private static readonly clockRefreshMs = 60_000;

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly readSurface: () => UtilitySurface;
    private readonly readSpace: () => SpaceState;
    private readonly readDownloads: () => Downloads | null;
    private readonly readSearchText: () => string;
    private readonly setSearchText: (text: string) => void;
    private readonly readFilter: () => UtilityFilter;
    private readonly setFilter: (filter: UtilityFilter) => void;
    private readonly onRestored: (tabId: string) => void;
    private readonly onClearHistory: () => void;
    private readonly onDismiss: () => void;
    private debouncedSearch = $state("");
    private readonly answer: CoreAnswer<UtilityList>;

    /** The latest core answer matching the surface currently shown, or null while transitioning. */
    public get currentAnswer(): UtilityListAnswer | null {
        const latest = this.answer.current;
        if (latest === null || latest.surface !== this.readSurface()) return null;
        return latest;
    }

    /** The grouped rows to display, newest first. */
    public get sections(): readonly UtilityListSection[] {
        return this.currentAnswer?.sections ?? [];
    }

    /** The empty state to display when no rows match, or null while populated or loading. */
    public get emptyState(): UtilityEmptyState | null {
        return this.currentAnswer?.emptyState ?? null;
    }

    /** The active filter reconciled by the core for the current surface. */
    public get activeFilter(): UtilityFilter {
        return this.currentAnswer?.filter ?? this.readFilter();
    }

    /** Whether the search field currently holds text that can be cleared. */
    public get hasSearchText(): boolean {
        return this.readSearchText().length > 0;
    }

    /** Localized label for the search field's clear button. */
    public get clearSearchLabel(): string {
        return UtilityListAnswerTexts.clearSearchLabel.text;
    }

    // #endregion

    // #region Constructors

    public constructor(
        session: Session,
        readSurface: () => UtilitySurface,
        readSpace: () => SpaceState,
        readDownloads: () => Downloads | null,
        readSearchText: () => string,
        setSearchText: (text: string) => void,
        readFilter: () => UtilityFilter,
        setFilter: (filter: UtilityFilter) => void,
        onRestored: (tabId: string) => void,
        onClearHistory: () => void,
        onDismiss: () => void,
    ) {
        this.session = session;
        this.readSurface = readSurface;
        this.readSpace = readSpace;
        this.readDownloads = readDownloads;
        this.readSearchText = readSearchText;
        this.setSearchText = setSearchText;
        this.readFilter = readFilter;
        this.setFilter = setFilter;
        this.onRestored = onRestored;
        this.onClearHistory = onClearHistory;
        this.onDismiss = onDismiss;
        this.answer = new CoreAnswer(session, () => this.buildQuery());
        $effect(() => this.debounceSearch());
        $effect(() => this.tickClock());
        $effect(() => this.acknowledgeDownloads());
    }

    // #endregion

    // #region Actions - Interaction

    public handleSearchInput(event: Event & { currentTarget: HTMLInputElement }): void {
        this.setSearchText(event.currentTarget.value);
    }

    public handleSearchKeydown(event: KeyboardEvent): void {
        if (!KeyboardKey.escape.matches(event) || this.readSearchText().length === 0) return;
        event.preventDefault();
        this.setSearchText("");
    }

    public clearSearch(): void {
        this.setSearchText("");
    }

    public openFilterMenu(button: HTMLButtonElement): void {
        const bounds = button.getBoundingClientRect();
        const surface = this.readSurface();
        const active = this.activeFilter;
        const entries: MenuEntry[] = surface.filters.map((option) => ({
            title: option.title,
            icon: option.symbol,
            checked: option === active,
            run: () => this.setFilter(option),
        }));
        if (surface.clearActionTitle !== null && surface.clearActionSymbol !== null) {
            entries.push("separator", {
                title: surface.clearActionTitle,
                icon: surface.clearActionSymbol,
                run: this.onClearHistory,
            });
        }
        void showContextMenu({ clientX: bounds.left, clientY: bounds.bottom }, entries);
    }

    public async restore(archived: ArchivedTabState): Promise<void> {
        const restored = await this.session.core
            .send(
                RestoreArchivedTab({
                    workspaceId: this.session.workspaceId,
                    windowId: this.session.windowId,
                    spaceId: this.readSpace().id,
                    tabId: archived.tab.id,
                }),
            )
            .then(
                () => true,
                () => false,
            );
        if (restored) this.onRestored(archived.tab.id);
    }

    public dismissIfBlank(event: MouseEvent): void {
        if (event.target === event.currentTarget) this.onDismiss();
    }

    private buildQuery(): UtilityList {
        const now = new Date();
        const localMidnight = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        return UtilityList({
            workspaceId: this.session.workspaceId,
            spaceId: this.readSpace().id,
            surface: this.readSurface(),
            filter: this.readFilter(),
            searchText: this.debouncedSearch,
            now,
            localMidnight,
            utcOffsetMinutes: -now.getTimezoneOffset(),
        });
    }

    private debounceSearch(): (() => void) | undefined {
        const text = this.readSearchText();
        if (text.length === 0) {
            this.debouncedSearch = text;
            return undefined;
        }
        const timer = setTimeout(() => {
            this.debouncedSearch = text;
        }, UtilityListController.searchDebounceMs);
        return () => clearTimeout(timer);
    }

    private tickClock(): () => void {
        const timer = setInterval(() => {
            this.answer.refresh();
        }, UtilityListController.clockRefreshMs);
        return () => clearInterval(timer);
    }

    private acknowledgeDownloads(): void {
        useCoreVersion(this.session);
        const surface = this.readSurface();
        const downloads = this.readDownloads();
        const profileId = this.readSpace().profileId;
        untrack(() => {
            if (surface !== UtilitySurface.downloads || downloads === null) return;
            if (downloads.of(profileId).some((download) => !download.isAcknowledged)) {
                downloads.acknowledge(profileId);
            }
        });
    }

    // #endregion
}
