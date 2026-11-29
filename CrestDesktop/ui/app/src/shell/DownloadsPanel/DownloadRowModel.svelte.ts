import { DownloadRowAction, type DownloadRowPresentation, type DownloadState } from "@crest/contracts";

import type { Downloads } from "../../Downloads.svelte";
import { type MenuEntry, showContextMenu } from "../../menus";
import type { DownloadRowWidth } from "./DownloadRowWidth.svelte";

/**
 * One download row in the Downloads list, matching the Mac's
 * `BrowserUtilityDownloadRow` and `BrowserDownloadRowPresentation`: lays the
 * core's presentation out inline or stacked by the row's width, offers the
 * finished file's destinations in a menu, and passes the row's actions on to
 * `Downloads`.
 */
export class DownloadRowModel {
    // #region Variables

    public readonly presentation: DownloadRowPresentation;
    private readonly downloads: Downloads;
    private readonly width: DownloadRowWidth;

    public get download(): DownloadState {
        return this.presentation.download;
    }

    public get needsAttention(): boolean {
        return this.download.phase.needsAttention;
    }

    public get canOpenPrimary(): boolean {
        return this.presentation.primaryDestination !== null;
    }

    public get isInline(): boolean {
        return this.presentation.allowsInlineLayout && this.width.isWide;
    }

    public get detailsClass(): string {
        if (this.isInline) return "download-details inline";
        return this.presentation.secondaryText !== null ? "download-details stacked" : "download-details single";
    }

    public get primaryTextClass(): string | undefined {
        return this.presentation.primaryNeedsAttention ? "download-danger" : undefined;
    }

    public get secondaryTextClass(): string | undefined {
        return this.presentation.secondaryNeedsAttention ? "download-danger" : undefined;
    }

    public get phaseToneColor(): string | undefined {
        const tone = this.presentation.phaseTone;
        return tone ? `var(--status-${tone.name}, var(--fg-secondary))` : undefined;
    }

    public get showsProgressRing(): boolean {
        return this.presentation.phaseSymbol === null && this.download.phase.isTransferring;
    }

    public get showsFileIcon(): boolean {
        return this.presentation.phaseSymbol === null && !this.download.phase.isTransferring;
    }

    public get showsFinishedMenuButton(): boolean {
        return this.presentation.primaryAction.opensDestinations && this.presentation.finishedDestinations.length > 0;
    }

    public get showsPrimaryActionButton(): boolean {
        return !this.presentation.primaryAction.opensDestinations;
    }

    // #endregion

    // #region Constructors

    public constructor(presentation: DownloadRowPresentation, downloads: Downloads, width: DownloadRowWidth) {
        this.presentation = presentation;
        this.downloads = downloads;
        this.width = width;
    }

    // #endregion

    // #region Actions - Commands

    public openPrimary(): void {
        const destination = this.presentation.primaryDestination;
        if (destination) this.downloads.open(this.download, destination);
    }

    public runSecondaryAction(): void {
        const action = this.presentation.secondaryAction;
        if (action) this.downloads.perform(this.download, action);
    }

    public runPrimaryAction(): void {
        this.downloads.perform(this.download, this.presentation.primaryAction);
    }

    public openFinishedMenu(event: MouseEvent & { currentTarget: HTMLButtonElement }): void {
        const bounds = event.currentTarget.getBoundingClientRect();
        void showContextMenu({ clientX: bounds.left, clientY: bounds.bottom }, this.menuEntries());
    }

    public openContextMenu(event: MouseEvent): void {
        event.preventDefault();
        const entries = this.menuEntries();
        if (entries.length > 0) void showContextMenu(event, entries);
    }

    private menuEntries(): MenuEntry[] {
        const entries: MenuEntry[] = this.presentation.finishedDestinations.map((destination) => ({
            title: destination.title,
            icon: destination.symbol,
            run: () => this.downloads.open(this.download, destination),
        }));
        if (this.presentation.canRemove) {
            if (entries.length > 0) entries.push("separator");
            entries.push({
                title: DownloadRowAction.remove.title,
                icon: DownloadRowAction.remove.symbol,
                run: () => this.downloads.perform(this.download, DownloadRowAction.remove),
            });
        }
        return entries;
    }

    // #endregion
}
