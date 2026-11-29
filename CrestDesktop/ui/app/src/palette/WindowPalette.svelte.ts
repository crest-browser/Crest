import { untrack } from "svelte";

import {
    type PaletteCommand,
    type PaletteSettingsPage,
    SettingsDestination,
    type ShortcutCommand,
    TabSurface,
} from "@crest/contracts";
import type { CrestCore } from "@crest/core-client";

import type { Session } from "../boot";
import { SettingsDestinations } from "../settings/SettingsDestinations.svelte";
import type { WindowSettings } from "../settings/WindowSettings";
import type { HeldModifiers } from "../shell/HeldModifiers.svelte";
import { ShownPage } from "../shell/ShownPage";
import type { WindowCommands } from "../shell/WindowCommands";
import type { WindowContents } from "../shell/WindowContents.svelte";
import type { WindowClipboard } from "../WindowClipboard";
import { type HeldKeys, type PaletteHost, PaletteModel } from "./palette-model";
import { suggestionFetcher } from "./suggestions";

// #region Types

/** A request for a Start Page's palette to start over, for the tab it names. */
export interface StartPageFocus {
    readonly tabId: string | null;
    readonly count: number;
}

// #endregion

/**
 * A window's command palette, as the Mac's: New Tab opens it with nothing
 * typed, Open Location with the shown tab's address, and the same keys put it
 * away again; on a Start Page, New Tab gives the page's own palette the
 * keyboard instead. A palette speaks for the Space and tab the window showed
 * when it opened, so another Space or tab puts it away. It is the host of
 * the palette it shows: the commands it lists and runs are the window's.
 */
export class WindowPalette implements PaletteHost {
    // #region Variables

    private readonly session: Session;
    private readonly contents: WindowContents;
    private readonly settings: WindowSettings;
    private readonly windowCommands: WindowCommands;
    private readonly clipboard: WindowClipboard;
    private readonly modifiers: HeldModifiers;
    private readonly destinations: SettingsDestinations;
    private opensNewTab = false;
    private openedSpaceId = "";
    private openedTabId: string | null = null;
    private openedPageId: string | null = null;

    /** The palette over the window, or null while none shows. */
    public model = $state.raw<PaletteModel | null>(null);

    /** A request for the Start Page's own palette to start over, for the tab it names. */
    public startPageFocus = $state.raw<StartPageFocus>({ tabId: null, count: 0 });

    /** Whether a palette shows over the window. */
    public get isOpen(): boolean {
        return this.model !== null;
    }

    public get core(): CrestCore {
        return this.session.core;
    }

    public get windowId(): string {
        return this.session.windowId;
    }

    public get workspaceId(): string {
        return this.session.workspaceId;
    }

    /** The Space the window showed when the palette opened. */
    public get spaceId(): string {
        return this.openedSpaceId;
    }

    public get tabId(): string | null {
        return this.openedTabId;
    }

    public get pageId(): string | null {
        return this.openedPageId;
    }

    /** The modifier keys held in the window now, which the palette reads as it opens, a moment after its keys. */
    public get heldKeys(): HeldKeys {
        return this.modifiers;
    }

    /** The commands the palette lists, as the window offers them. */
    public get commands(): readonly PaletteCommand[] {
        return this.windowCommands.paletteCommands;
    }

    /** The pages of Settings the palette finds, as the core's catalog offers them here. */
    public get settingsPages(): readonly PaletteSettingsPage[] {
        return this.destinations.palettePages;
    }

    /** Fetches the search engine's suggestions, where Crest's Chromium can; a development window has none. */
    public readonly fetchSuggestions: ((address: string) => Promise<readonly string[]>) | undefined;

    // #endregion

    // #region Constructors

    public constructor(
        session: Session,
        contents: WindowContents,
        settings: WindowSettings,
        commands: WindowCommands,
        clipboard: WindowClipboard,
        modifiers: HeldModifiers,
    ) {
        this.session = session;
        this.contents = contents;
        this.settings = settings;
        this.windowCommands = commands;
        this.clipboard = clipboard;
        this.modifiers = modifiers;
        this.destinations = new SettingsDestinations(session);
        // Crest's Chromium fetches the search engine's suggestions, as the Mac app does.
        this.fetchSuggestions = suggestionFetcher(session.shell);
        $effect(() => this.dismissWhenMoved());
    }

    // #endregion

    // #region Actions - Opening

    /** Opens the palette for a new tab, or puts away one open for a new tab, as New Tab does. */
    public toggleNewTab(): void {
        if (this.startPageTakesNewTab()) return;
        if (this.model && this.opensNewTab) {
            this.dismiss();
            return;
        }
        this.openNewTab();
    }

    /** Opens the palette on `address`, or puts away one open on a location, as Open Location does. */
    public toggleLocation(address: string | null): void {
        if (this.model && !this.opensNewTab) {
            this.dismiss();
            return;
        }
        this.openLocation(address);
    }

    /** Opens the palette with nothing typed, or gives a Start Page's own palette the keyboard. */
    public openNewTab(): void {
        if (this.startPageTakesNewTab()) return;
        this.open(true, { kind: "newTab" });
    }

    /** Opens the palette on `address`, or on the shown tab's address when none is given. */
    public openLocation(address: string | null): void {
        const typed = address ?? this.contents.tab?.url ?? this.contents.page?.live.url ?? "";
        this.open(false, { kind: "editLocation", address: typed });
    }

    private open(opensNewTab: boolean, mode: ConstructorParameters<typeof PaletteModel>[1]): void {
        const space = this.contents.space;
        if (!space) return;
        this.model?.close();
        this.opensNewTab = opensNewTab;
        this.openedSpaceId = space.id;
        this.openedTabId = this.contents.tabId;
        this.openedPageId = this.contents.page?.id ?? null;
        this.model = new PaletteModel(this, mode);
    }

    /** On a Start Page, New Tab puts the overlay away and gives the page's own palette the keyboard, starting over. */
    private startPageTakesNewTab(): boolean {
        const tab = this.contents.tab;
        if (tab?.surface !== TabSurface.startPage) return false;
        this.dismiss();
        this.startPageFocus = { tabId: tab.id, count: this.startPageFocus.count + 1 };
        return true;
    }

    // #endregion

    // #region Actions - Host

    /** Puts the palette away; a palette reopened before the next frame keeps its query focused. */
    public dismiss(): void {
        const model = this.model;
        if (!model) return;
        model.close();
        this.model = null;
        requestAnimationFrame(() => this.model === null && ShownPage.focus());
    }

    /** Runs a command the person picked, once the palette is away, so it acts on the window behind it. */
    public runCommand(command: ShortcutCommand): void {
        this.windowCommands.runFromPalette(command);
    }

    /** Copies an answer the palette gives, such as the calculator's. */
    public copy(text: string): void {
        this.clipboard.copyText(text);
    }

    /** Opens Settings at the page the palette's Settings Pages named. */
    public openSettings(page: string): void {
        this.dismiss();
        const destination = SettingsDestination.named(page);
        if (destination) this.settings.openPage(destination);
    }

    /** Another Space or tab puts the palette away. */
    private dismissWhenMoved(): void {
        const spaceId = this.contents.space?.id;
        const tabId = this.contents.tabId;
        untrack(() => {
            if (this.model && (this.openedSpaceId !== spaceId || this.openedTabId !== tabId)) this.dismiss();
        });
    }

    // #endregion
}
