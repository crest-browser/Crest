import {
    DownloadRowAction,
    DownloadRowActionKinds,
    type DownloadRowPresentation,
    DownloadRowPresentationStatics,
    type DownloadState,
} from "@crest/contracts";

import type { Downloads } from "../../Downloads.svelte";
import { type MenuEntry, showContextMenu } from "../../menus";

/**
 * Drives one download row in the Downloads list, matching the Mac's
 * `BrowserUtilityDownloadRow` and `BrowserDownloadRowPresentation`: measures
 * row width for inline vs. stacked details, builds finished-file menus from
 * core destinations, and forwards row actions to `Downloads`.
 */
export class DownloadRowController {
    // #region Variables

    private readonly readPresentation: () => DownloadRowPresentation;
    private readonly readDownloads: () => Downloads;
    private isWide = $state(false);

    public get presentation(): DownloadRowPresentation {
        return this.readPresentation();
    }

    public get download(): DownloadState {
        return this.presentation.download;
    }

    public get needsAttention(): boolean {
        return this.download.phase.needsAttention;
    }

    public get canOpenPrimary(): boolean {
        return this.presentation.primaryDestination !== null;
    }

    public get primaryLabelTitle(): string | undefined {
        const destination = this.presentation.primaryDestination;
        return destination ? `${destination.title} ${this.download.filename}` : undefined;
    }

    public get primaryAriaLabel(): string {
        const destination = this.presentation.primaryDestination;
        return destination ? `${destination.title} ${this.download.filename}` : this.download.filename;
    }

    public get isInline(): boolean {
        return this.presentation.allowsInlineLayout && this.isWide;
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
        return (
            this.presentation.primaryAction.kind === DownloadRowActionKinds.Open &&
            this.presentation.finishedDestinations.length > 0
        );
    }

    public get showsPrimaryActionButton(): boolean {
        return this.presentation.primaryAction.kind !== DownloadRowActionKinds.Open;
    }

    // #endregion

    // #region Constructors

    public constructor(readPresentation: () => DownloadRowPresentation, readDownloads: () => Downloads) {
        this.readPresentation = readPresentation;
        this.readDownloads = readDownloads;
    }

    // #endregion

    // #region Actions - Layout

    /** Observes the row element's width against `DownloadRowPresentationStatics.inlineMinimumWidth`. */
    public observeWidth(element: HTMLDivElement): () => void {
        const observer = new ResizeObserver(() => {
            this.isWide = element.clientWidth >= DownloadRowPresentationStatics.inlineMinimumWidth;
        });
        observer.observe(element);
        return () => observer.disconnect();
    }

    // #endregion

    // #region Actions - Commands

    public openPrimary(): void {
        const destination = this.presentation.primaryDestination;
        if (destination) this.readDownloads().openDestination(this.download, destination);
    }

    public runSecondaryAction(): void {
        const action = this.presentation.secondaryAction;
        if (action) this.readDownloads().performAction(this.download, action);
    }

    public runPrimaryAction(): void {
        this.readDownloads().performAction(this.download, this.presentation.primaryAction);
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
        const downloads = this.readDownloads();
        const download = this.download;
        const entries: MenuEntry[] = this.presentation.finishedDestinations.map((destination) => ({
            title: destination.title,
            icon: destination.symbol,
            run: () => downloads.openDestination(download, destination),
        }));
        if (this.presentation.canRemove) {
            if (entries.length > 0) entries.push("separator");
            entries.push({
                title: DownloadRowAction.remove.title,
                icon: DownloadRowAction.remove.symbol,
                run: () => downloads.remove(download),
            });
        }
        return entries;
    }

    // #endregion
}
