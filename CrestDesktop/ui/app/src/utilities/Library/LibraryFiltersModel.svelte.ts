import {
    ChooseLibraryLayout,
    ClearLibrary,
    type LibraryChip,
    type LibraryField,
    LibraryLayout,
    type LibrarySelection,
    type UtilityFilter,
    type UtilitySurface,
} from "@crest/contracts";

import type { Session } from "../../Session";
import type { UtilityListModel } from "../UtilityListModel.svelte";
import type { UtilityPresentation } from "../UtilityPresentation.svelte";

// #region Types

interface LibraryReview {
    readonly surface: UtilitySurface;
    readonly selection: LibrarySelection;
    readonly count: number;
    readonly title: string;
    readonly lines: string[];
    readonly scope: string;
}

// #endregion

/** BrowserLibraryFilters on the Mac. Only the answer to the current search may open a review. */
export class LibraryFiltersModel {
    // #region Static Variables

    private static readonly dates = new Intl.DateTimeFormat(undefined, { dateStyle: "medium" });
    public static readonly filters = "Filters";
    public static readonly customRange = "Custom Range";
    public static readonly dateRange = "Date Range";
    public static readonly add = "Add Filter";
    public static readonly clear = "Clear";
    public static readonly reset = "Reset";
    public static readonly cancel = "Cancel";
    public static readonly apply = "Apply";
    public static readonly include = "Include";
    public static readonly exclude = "Exclude";
    public static readonly from = "From";
    public static readonly through = "Through";

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly list: UtilityListModel;
    private readonly presentation: UtilityPresentation;
    private editing: LibraryChip | null = null;
    public anchor = $state.raw<DOMRect | null>(null);
    public review = $state.raw<LibraryReview | null>(null);
    public field = $state.raw<LibraryField | null>(null);
    public value = $state("");
    public excluded = $state(false);
    public showsRange = $state(false);
    public start = $state("");
    public end = $state("");

    public get shortcuts(): readonly LibraryField[] {
        return this.list.surface.fields.filter((field) => field.suggestsHosts || field.offersRange);
    }
    public get fields(): readonly LibraryField[] {
        return this.list.surface.fields.filter((field) => !field.suggestsHosts && !field.offersRange);
    }
    public get filterLabel(): string {
        return this.list.surface.filterLabel;
    }
    public get heading(): string {
        return this.list.surface.libraryViewTitle;
    }
    public get nextLayout(): LibraryLayout {
        return LibraryLayout.all.find((candidate) => candidate !== this.list.layout) ?? this.list.layout;
    }
    public get websites(): readonly string[] {
        const query = this.value.trim().toLowerCase();
        return (this.list.reviewed?.websites ?? []).filter((host) => host.toLowerCase().includes(query)).slice(0, 100);
    }
    public get chips(): readonly LibraryChip[] {
        return this.presentation.chips;
    }
    public get hasSeveral(): boolean {
        return this.chips.length > 1;
    }
    public get acceptsText(): boolean {
        return this.field?.choices.length === 0;
    }
    public get today(): string {
        return this.dateString(new Date());
    }
    public get validRange(): boolean {
        return Boolean(this.start && this.end && this.start <= this.end && this.end <= this.today);
    }
    public get hasValue(): boolean {
        return this.value.trim().length > 0;
    }
    public get canExclude(): boolean {
        return !this.field?.offersRange;
    }
    public get selection(): LibrarySelection | null {
        const answer = this.list.reviewed;
        return answer && "selection" in answer ? answer.selection : null;
    }
    public get count(): number {
        const set = this.selection;
        return set ? set.history.length + set.archive.length + set.downloads.length : 0;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session, list: UtilityListModel, presentation: UtilityPresentation) {
        this.session = session;
        this.list = list;
        this.presentation = presentation;
    }

    // #endregion

    // #region Actions - Filtering

    public static focus(input: HTMLInputElement): void {
        input.focus({ preventScroll: true });
        input.select();
    }

    public setExcluded(excluded: boolean): void {
        this.excluded = excluded;
    }

    public applied(field: LibraryField): boolean {
        return this.chips.some((chip) => chip.field === field);
    }

    public selected(choice: UtilityFilter): boolean {
        return choice === this.editing?.choice;
    }

    public label(chip: LibraryChip): string {
        const prefix = chip.excluded ? "Exclude " : "";
        if (chip.choice) return prefix + chip.choice.title;
        if (chip.start && chip.until)
            return LibraryFiltersModel.dates.formatRange(chip.start, new Date(chip.until.getTime() - 1));
        return prefix + (chip.field.suggestsHosts ? "" : chip.field.label + " · ") + chip.value;
    }

    public removeLabel(chip: LibraryChip): string {
        return "Remove " + this.label(chip);
    }

    public open(element: Element, chip: LibraryChip | null = null): void {
        this.review = null;
        this.anchor = element.getBoundingClientRect();
        this.editing = chip;
        this.field = chip?.field ?? null;
        this.excluded = chip?.excluded ?? false;
        this.value = chip?.value ?? "";
        this.showsRange = Boolean(chip?.start);
        this.start = this.dateString(chip?.start ?? new Date());
        this.end = this.dateString(chip?.until ? new Date(chip.until.getTime() - 1) : new Date());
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

    public submit(event: SubmitEvent): void {
        event.preventDefault();
        this.apply();
    }

    public apply(choice: UtilityFilter | null = null, text = this.value): void {
        const field = this.field;
        if (!field) return;
        const range = field.offersRange && !choice;
        const value = this.acceptsText ? text.trim() : "";
        if ((range && !this.validRange) || (this.acceptsText && !value)) return;
        const start = range ? new Date(this.start + "T00:00:00") : null;
        const until = range ? new Date(this.end + "T00:00:00") : null;
        if (until) until.setDate(until.getDate() + 1);
        const keep = this.chips.filter(
            (chip) =>
                chip !== this.editing &&
                (chip.field !== field || (!field.offersRange && (chip.choice !== choice || chip.value !== value))),
        );
        this.presentation.chips = [...keep, { field, choice, value, excluded: this.excluded, start, until }];
        this.close();
    }

    public remove(chip: LibraryChip): void {
        this.presentation.chips = this.chips.filter((item) => item !== chip);
    }
    public reset(): void {
        this.presentation.chips = [];
    }
    public close(): void {
        this.anchor = null;
        this.review = null;
    }

    private dateString(date: Date): string {
        return new Date(date.getTime() - date.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
    }

    // #endregion

    // #region Actions - Clearing

    public confirm(element: Element): void {
        const selection = this.selection;
        if (!selection || !this.count) return;
        const lines: string[] = [];
        if (selection.history.length)
            lines.push(
                `History entries: ${selection.history.length}. All visits to these addresses will be removed from this Space and its linked Spaces.`,
            );
        if (selection.archive.length) lines.push(`Archived tabs: ${selection.archive.length}`);
        if (selection.downloads.length)
            lines.push(`Download records: ${selection.downloads.length}. Downloaded files stay on disk.`);
        const title = `Clear ${this.count} from ${this.heading}?`;
        const scope = [this.presentation.searchText, ...this.chips.map((chip) => this.label(chip))]
            .filter(Boolean)
            .join(" · ");
        this.review = { selection, surface: this.list.surface, count: this.count, title, scope, lines };
        this.anchor = element.getBoundingClientRect();
    }

    public clear(): void {
        const review = this.review;
        this.close();
        if (
            !review ||
            this.presentation.space?.id !== this.list.spaceId ||
            this.presentation.surface !== review.surface
        )
            return;
        void this.session.core
            .send(
                ClearLibrary({
                    workspaceId: this.session.workspaceId,
                    spaceId: this.list.spaceId,
                    surface: review.surface,
                    selection: review.selection,
                }),
            )
            .catch(() => undefined);
    }

    // #endregion

    // #region Actions - Layout

    public switchLayout(): void {
        void this.session.core.send(ChooseLibraryLayout({ layout: this.nextLayout })).catch(() => undefined);
    }

    // #endregion
}
