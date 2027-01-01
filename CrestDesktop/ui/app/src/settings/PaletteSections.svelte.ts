import {
    Catalog,
    type Intent,
    LimitPaletteSource,
    MenuLabel,
    MovePaletteSection,
    type PalettePreferences,
    PalettePreferencesStatics,
    type PaletteSourceChoice,
    SetPaletteSourceOffered,
    TextFormat,
    TextJoinStyle,
} from "@crest/contracts";

import { LiftDistance } from "../core/LiftDistance";
import { PointerDrag, type PointerDragSource, type PointerPlace } from "../core/PointerDrag.svelte";
import type { SettingsSender } from "./SettingsIntent";

// #region Types

export interface PaletteSectionSource {
    readonly session: { readonly workspaceId: string; readonly core: SettingsSender };
    preferences(): PalettePreferences | undefined;
}

// #endregion

/** Keeps a drag local until release. The core applies the same move as the arrows. */
export class PaletteSections implements PointerDragSource {
    // #region Static Variables

    private static readonly lift = LiftDistance.around(4);

    // #endregion

    // #region Variables

    private readonly source: PaletteSectionSource;
    private readonly pointer = new PointerDrag(this, PaletteSections.lift);
    private picked: PaletteSourceChoice | null = null;
    private origin = 0;
    private rowHeight = 0;
    private destination = $state<number | null>(null);
    private readonly ordered = $derived(this.palette.sources.filter((choice) => choice.source.isArranged));

    /** The numbers of rows a section may be set to show, as the core offers them. */
    public readonly limits: readonly number[] = PalettePreferencesStatics.offeredLimits;

    /** What assistive technologies call the arrows that move a section up and down. */
    public readonly moveUpTitle = MenuLabel.moveUp.text;
    public readonly moveDownTitle = MenuLabel.moveDown.text;

    /** The kinds the person places among the sections, in their order. */
    public get choices(): readonly PaletteSourceChoice[] {
        const rows = this.ordered;
        if (this.destination === null || !this.picked) return rows;
        const from = rows.indexOf(this.picked);
        if (from < 0 || this.destination === from) return rows;
        const preview = rows.toSpliced(from, 1);
        preview.splice(this.destination, 0, this.picked);
        return preview;
    }

    private get palette(): PalettePreferences {
        return this.source.preferences() ?? PalettePreferencesStatics.default;
    }

    // #endregion

    // #region Constructors

    public constructor(source: PaletteSectionSource) {
        this.source = source;
    }

    // #endregion

    // #region Actions - Reading

    /** The most rows `choice` shows: the person's number, else its kind's own. */
    public limitOf(choice: PaletteSourceChoice): number {
        return choice.limit ?? choice.source.defaultLimit;
    }

    /** What the menu calls `limit` rows. */
    public limitTitle(limit: number): string {
        return Catalog.text("Up to %lld", limit);
    }

    /** What assistive technologies call `choice`'s menu of limits. */
    public limitLabel(choice: PaletteSourceChoice): string {
        return TextFormat.shared.join(TextJoinStyle.comma, [choice.source.title, Catalog.text("Results shown")]);
    }

    /** Whether `choice` can move `by` places, staying among the sections. */
    public canMove(choice: PaletteSourceChoice, by: number): boolean {
        const to = this.ordered.indexOf(choice) + by;
        return to >= 0 && to < this.ordered.length;
    }

    // #endregion

    // #region Actions - Dragging

    public begin(event: PointerEvent & { currentTarget: HTMLElement }, choice: PaletteSourceChoice): void {
        if (!PointerDrag.takes(event)) return;
        this.pointer.begin(event);
        this.picked = choice;
    }

    public canLift(): boolean {
        return this.ordered.length > 1;
    }

    public lift(pressed: HTMLElement, start: PointerPlace): Element | null {
        const row = pressed.closest(".settings-row");
        if (!row || !this.picked || !this.ordered.includes(this.picked)) return null;
        this.rowHeight = row.getBoundingClientRect().height;
        this.origin = start.y;
        return this.rowHeight > 0 ? row.parentElement : null;
    }

    public follow(place: PointerPlace): void {
        if (!this.picked) return;
        const from = this.ordered.indexOf(this.picked);
        const offset = Math.round((place.y - this.origin) / this.rowHeight);
        this.destination = Math.max(0, Math.min(this.ordered.length - 1, from + offset));
    }

    public drop(): void {
        const from = this.picked ? this.ordered.indexOf(this.picked) : -1;
        if (this.picked && this.destination !== null && from >= 0 && this.destination !== from) {
            this.move(this.picked, this.destination - from);
        }
        this.putBack();
    }

    public putBack(): void {
        this.destination = null;
        this.picked = null;
    }

    // #endregion

    // #region Actions - Editing

    /** Moves `choice` `by` places among the sections. */
    public move(choice: PaletteSourceChoice, by: number): void {
        const index = this.ordered.indexOf(choice) + by;
        this.send(MovePaletteSection({ workspaceId: this.source.session.workspaceId, source: choice.source, index }));
    }

    /** Shows `choice`'s kind or not. */
    public offer(choice: PaletteSourceChoice, isOffered: boolean): void {
        this.send(
            SetPaletteSourceOffered({ workspaceId: this.source.session.workspaceId, source: choice.source, isOffered }),
        );
    }

    /**
     * Has `choice` show the number of rows its menu picked; the menu goes back
     * to the number the core holds until the core's answer holds the new one.
     */
    public pickLimit(choice: PaletteSourceChoice, menu: HTMLSelectElement): void {
        const limit = Number(menu.value);
        menu.value = String(this.limitOf(choice));
        this.send(LimitPaletteSource({ workspaceId: this.source.session.workspaceId, source: choice.source, limit }));
    }

    private send(intent: Intent): void {
        void this.source.session.core.send(intent).catch(() => undefined);
    }

    // #endregion
}
