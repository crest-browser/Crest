import {
    ChooseLibraryLayout,
    type ClearWindowLibrary,
    type LibraryChip,
    type LibraryClearOffer,
    type LibraryField,
    type LibraryFilterEdit,
    type LibraryFilterOption,
    LibraryFilterOptions,
    LibraryLayout,
    PickLibraryFilter,
    RemoveLibraryFilters,
    SetLibraryDateRange,
    TypeLibraryFilter,
} from "@crest/contracts";

import { CoreAnswer } from "../../core/CoreAnswer.svelte";
import type { Session } from "../../Session";
import type { UtilityListModel } from "../UtilityListModel.svelte";
import type { UtilityPresentation } from "../UtilityPresentation.svelte";
import { LibraryCalendarModel } from "./LibraryCalendarModel.svelte";
import { LibraryRefresh } from "./LibraryRefresh";

// #region Types

interface ClearConfirmation {
    readonly action: ClearWindowLibrary;
    readonly count: number;
    readonly title: string;
    readonly lines: string[];
    readonly scope: string;
}

// #endregion

/**
 * BrowserLibraryFilters and BrowserLibraryFilterEditor on the Mac: the strip's
 * chips, and the flyout's pages, the fields first, then one field's choices or
 * text, then Date's custom range. Only the answer to the current search may
 * open a review.
 */
export class LibraryFiltersModel {
    // #region Static Variables

    private static readonly thisYearDays = new Intl.DateTimeFormat(undefined, { month: "short", day: "numeric" });
    private static readonly days = new Intl.DateTimeFormat(undefined, {
        year: "numeric",
        month: "short",
        day: "numeric",
    });
    public static readonly filters = "Filters";
    public static readonly customRange = "Custom Range";
    public static readonly add = "Add Filter";
    public static readonly remove = "Remove Filter";
    public static readonly clear = "Clear";
    public static readonly reset = "Reset";
    public static readonly resetFilters = "Reset Filters";
    public static readonly cancel = "Cancel";
    public static readonly back = "Back";
    public static readonly applyRange = "Apply Range";
    public static readonly include = "Include";
    public static readonly exclude = "Exclude";
    public static readonly applied = "Applied";

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly list: UtilityListModel;
    private readonly presentation: UtilityPresentation;
    private readonly offered: CoreAnswer<LibraryFilterOptions>;
    private viewId: string | null = null;
    private editing = $state.raw<LibraryChip | null>(null);
    public anchor = $state.raw<DOMRect | null>(null);
    public review = $state.raw<ClearConfirmation | null>(null);
    /** The field whose page the flyout shows, or null on the page of fields. */
    public field = $state.raw<LibraryField | null>(null);
    public value = $state("");
    public excluded = $state(false);
    /** Whether the flyout shows the field's custom range. */
    public showsRange = $state(false);
    public readonly calendar = new LibraryCalendarModel();

    /** Website and Date on the first card, the view's other fields on the second. */
    public get fieldGroups(): readonly (readonly LibraryField[])[] {
        return this.list.surface.fieldGroups;
    }
    public get filterLabel(): string {
        return this.list.surface.filterLabel;
    }
    public get heading(): string {
        return this.list.surface.libraryViewTitle;
    }
    /** The title of the page the flyout shows. */
    public get pageTitle(): string {
        return this.showsRange ? LibraryFiltersModel.customRange : (this.field?.label ?? this.filterLabel);
    }
    /** The days the custom range covers, under its page's title. */
    public get pageSubtitle(): string | null {
        const start = this.calendar.start;
        return this.showsRange && start ? this.days(start, this.calendar.end ?? start) : null;
    }
    public get nextLayout(): LibraryLayout {
        return LibraryLayout.all.find((candidate) => candidate !== this.list.layout) ?? this.list.layout;
    }
    /** An old field, search, Space or choice of Include or Exclude cannot supply the rows shown now. */
    public get options(): readonly LibraryFilterOption[] {
        const question = this.question();
        return question ? (this.offered.freshFor(question) ?? []) : [];
    }
    /** The range the chip being edited covers, beside Custom Range. */
    public get customRangeValue(): string | null {
        const editing = this.editing;
        return editing?.start ? this.name(editing) : null;
    }
    public get chips(): readonly LibraryChip[] {
        return this.presentation.chips;
    }
    public get hasSeveral(): boolean {
        return this.chips.length > 1;
    }
    public get canApplyRange(): boolean {
        return this.calendar.start !== null;
    }
    private get selection(): LibraryClearOffer | null {
        const answer = this.list.reviewed;
        return answer && "review" in answer ? answer.review : null;
    }
    public get count(): number {
        return this.selection?.count ?? 0;
    }
    public get clearTitle(): string {
        return `${LibraryFiltersModel.clear} ${this.count}`;
    }
    public get clearHelp(): string {
        return `Clear ${this.count} from ${this.heading}`;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session, list: UtilityListModel, presentation: UtilityPresentation) {
        this.session = session;
        this.list = list;
        this.presentation = presentation;
        this.offered = new CoreAnswer<LibraryFilterOptions>(
            session,
            () => this.question(),
            null,
            LibraryRefresh.shared,
        );
    }

    // #endregion

    // #region Actions - Wording

    public static focus(input: HTMLInputElement): void {
        input.focus({ preventScroll: true });
        input.select();
    }

    /** What the chip matches, without its field: a choice, a range of days or the text it looks for. */
    public name(chip: LibraryChip): string {
        if (chip.choice) return chip.choice.title;
        if (chip.start && chip.until) return this.days(chip.start, new Date(chip.until.getTime() - 1));
        return chip.value;
    }

    /** The chip as its capsule reads: a website or a choice names itself, while text names its field. */
    public title(chip: LibraryChip): string {
        const shown = chip.field.namesText ? `${chip.field.label} · ${this.name(chip)}` : this.name(chip);
        return chip.excluded ? `Exclude ${shown}` : shown;
    }

    /** The chip as its field's row in the flyout shows it. */
    public summary(chip: LibraryChip): string {
        return chip.excluded ? `Exclude ${this.name(chip)}` : this.name(chip);
    }

    public removeLabel(chip: LibraryChip): string {
        return `Remove ${this.title(chip)}`;
    }

    /** What a field's row shows: the one filter it applies, or how many. */
    public fieldValue(field: LibraryField): string | null {
        const applied = this.chips.filter((chip) => chip.field === field);
        return applied.length === 1 ? this.summary(applied[0]) : applied.length ? `${applied.length}` : null;
    }

    public applies(field: LibraryField): boolean {
        return this.chips.some((chip) => chip.field === field);
    }

    /** Days as short as they read: one day alone, and a range within this year without its year. */
    private days(first: Date, last: Date): string {
        const year = new Date().getFullYear();
        const thisYear = first.getFullYear() === year && last.getFullYear() === year;
        const format = thisYear ? LibraryFiltersModel.thisYearDays : LibraryFiltersModel.days;
        return format.formatRange(first, last < first ? first : last);
    }

    // #endregion

    // #region Actions - Filtering

    private question(): LibraryFilterOptions | null {
        if (!this.anchor || !this.field || this.showsRange || this.review || !this.list.reviewed) return null;
        return LibraryFilterOptions({
            workspaceId: this.session.workspaceId,
            spaceId: this.list.spaceId,
            surface: this.list.surface,
            field: this.field,
            text: this.value,
            excluded: this.excluded,
            visit: this.list.visit,
            websiteLimit: 100,
        });
    }

    public setExcluded(excluded: boolean): void {
        this.excluded = excluded;
    }

    public open(element: Element, chip: LibraryChip | null = null): void {
        this.review = null;
        this.viewId = this.presentation.viewId;
        this.anchor = element.getBoundingClientRect();
        this.editing = chip;
        this.field = chip?.field ?? null;
        this.excluded = chip?.excluded ?? false;
        // A website is picked from the list, which opens unfiltered; text opens as it was typed, to change it.
        this.value = chip?.field.namesText ? chip.value : "";
        this.showsRange = Boolean(chip?.start);
        const today = LibraryCalendarModel.dayOf(new Date());
        this.calendar.reset(chip?.start ?? today, chip?.until ? new Date(chip.until.getTime() - 1) : today);
    }

    public showRange(): void {
        this.showsRange = true;
    }

    public back(): void {
        if (this.showsRange) this.showsRange = false;
        else this.choose(null);
    }

    public choose(field: LibraryField | null): void {
        this.field = field;
        this.value = "";
        this.excluded = false;
    }

    /** Return adds the text typed, as its row does. */
    public submit(event: SubmitEvent): void {
        event.preventDefault();
        if (!this.field || !this.value.trim()) return;
        this.apply(TypeLibraryFilter({ field: this.field, text: this.value, excluded: this.excluded }));
    }

    public add(chip: LibraryChip): void {
        this.apply(PickLibraryFilter({ chip, fromWebsiteMenu: false }));
    }

    private apply(edit: LibraryFilterEdit): void {
        this.presentation.editFilters(this.viewId, edit, this.editing);
        this.close();
    }

    /** Applies the days chosen, both ends included: the chip keeps the midnight after the last. */
    public applyRange(): void {
        const start = this.calendar.start;
        if (!start) return;
        const last = this.calendar.end ?? start;
        const until = new Date(last.getFullYear(), last.getMonth(), last.getDate() + 1);
        this.apply(SetLibraryDateRange({ start, until }));
    }

    public remove(chip: LibraryChip | null): void {
        this.presentation.editFilters(this.presentation.viewId, RemoveLibraryFilters({ chip }), null);
    }

    public reset(): void {
        this.remove(null);
    }

    public close(): void {
        this.anchor = null;
        this.review = null;
    }

    // #endregion

    // #region Actions - Clearing

    public async confirm(element: Element): Promise<void> {
        const offer = this.selection;
        if (!offer) return;
        const selection = (await this.session.core.query(offer.request).catch(() => null))?.review;
        if (!selection || this.selection !== offer || !element.isConnected) return;
        const lines: string[] = [];
        if (selection.historyCount) lines.push(`History entries: ${selection.historyCount}`);
        if (selection.archiveCount) lines.push(`Archived tabs: ${selection.archiveCount}`);
        if (selection.downloadCount)
            lines.push(`Download records: ${selection.downloadCount}`, "Downloaded files stay on disk.");
        const title = `Clear ${selection.count} from ${this.heading}?`;
        const scope = [this.presentation.searchText, ...this.chips.map((chip) => this.title(chip))]
            .filter(Boolean)
            .join(" · ");
        this.review = { action: selection.clear, count: selection.count, title, scope, lines };
        this.anchor = element.getBoundingClientRect();
    }

    public clear(): void {
        const review = this.review;
        this.close();
        if (!review) return;
        void this.session.core.send(review.action).catch(() => {});
    }

    // #endregion

    // #region Actions - Layout

    public switchLayout(): void {
        void this.session.core.send(ChooseLibraryLayout({ layout: this.nextLayout })).catch(() => undefined);
    }

    // #endregion
}
