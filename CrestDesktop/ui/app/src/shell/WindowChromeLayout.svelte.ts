import { untrack } from "svelte";

import {
    AppearanceNumber,
    PeekLabel,
    SettingsSection,
    SidebarChromeLabel,
    type SpaceState,
    type TabState,
    TextFormat,
    WindowChromeLabel,
} from "@crest/contracts";

import { PresentationPickup } from "../animation/PresentationPickup";
import { BrandColorStyle } from "../appearance/BrandColorStyle";
import type { Session } from "../Session";
import { ChromeLook } from "../spaces/ChromeLook.svelte";
import { SpacePager } from "../spaces/SpacePager";
import type { WindowSidebar } from "./Sidebar/WindowSidebar.svelte";
import { SidebarLayoutStore } from "./SidebarLayoutStore";
import { SidebarPresentation } from "./SidebarPresentation";
import { SidebarTreatments } from "./SidebarTreatments";
import { WindowFrameState } from "./WindowFrameState";

// #region Types

/** The window and Spaces whose chrome is drawn. */
interface ChromeLayoutSource {
    readonly session: Session;
    readonly spaces: readonly SpaceState[];
}

// #endregion

/** The desktop window's page and sidebar geometry, as the Mac's BrowserWindowState keeps it. */
export class WindowChromeLayout {
    // #region Static Variables

    /** Formats the split card's accessibility label. */
    private static readonly text = TextFormat.shared;

    // #endregion

    // #region Variables

    /** The window and its Spaces. */
    private readonly source: ChromeLayoutSource;

    /** The width last saved to this device. */
    private committedWidth: number;

    /** Whether the sidebar was docked when its presentation was last saved. */
    private presentedBefore: boolean;

    /** The sidebar's morph between the dock, floating card and reveal edge. */
    public readonly sidebarMorph: WindowSidebar["morph"];

    /** The sidebar reveal edge's portal target, above the page area. */
    public edgeHost = $state<HTMLDivElement | null>(null);

    /** The element that takes the Space's chrome look. */
    public windowRoot = $state<HTMLDivElement | null>(null);

    /** The sidebar's current placement. */
    public sidebar: SidebarPresentation;

    /** The current sidebar width in pixels, including while resizing. */
    public sidebarWidth: number;

    /** The current device appearance preferences. */
    public readonly appearance: Session["appearance"]["current"];

    /** The appearance choices that dress the window's tabs, folders and address field. */
    public readonly treatments: SidebarTreatments;

    /** Whether the shell frame has no rounded corners. */
    public readonly cornerless: boolean;

    /** The gap between the page, the window border and the sidebar. */
    public readonly pageSeam: number;

    /** The page card's corner follows the window's. */
    public readonly pageCorner: number;

    /** Whether the address bar sits on the page cards. */
    public readonly topAddress: boolean;

    /** The border and seam together, in pixels. */
    public get windowInset(): number {
        return this.appearance.windowBorderWidth + this.pageSeam;
    }

    /** The symbol on the leading card's sidebar toggle. */
    public get dockSymbol(): string {
        return this.appearance.sidebarOnRight ? "sidebar.right" : "sidebar.left";
    }

    /** The leading card's sidebar toggle label. */
    public get dockLabel(): string {
        return SidebarChromeLabel.dockSidebar.text;
    }

    /** The common address bar's accessibility label. */
    public get addressBarLabel(): string | undefined {
        return SettingsSection.addressBar.title ?? undefined;
    }

    /** The pointer pickup respects the device's motion preference. */
    public get sidebarHoverPickup(): string {
        return this.source.session.appearance.sidebarMotionFactor ? `${PresentationPickup.pointer}ms` : "0ms";
    }

    /** The chosen accent, where the window's accent overrides its Space's color. */
    public get customAccent(): string | undefined {
        const accent = this.source.session.appearance.customAccent;
        return accent ? BrandColorStyle.css(accent) : undefined;
    }

    /** The selected-tab fill used with a device accent override. */
    public get customSelectedFill(): string | undefined {
        return this.source.session.appearance.customAccent
            ? "color-mix(in srgb, var(--chrome-accent) 18%, var(--surface-selected))"
            : undefined;
    }

    // #endregion

    // #region Constructors

    /** Follows the pager's look and restores the sidebar placement saved on this device. */
    public constructor(opened: Session, source: ChromeLayoutSource, windowSidebar: WindowSidebar) {
        this.source = source;
        this.appearance = $derived(this.source.session.appearance.current);
        this.treatments = new SidebarTreatments(opened.appearance);
        this.cornerless = $derived(WindowFrameState.isCornerless(this.source.session.shell));
        this.pageSeam = $derived(
            (this.appearance.windowBorderWidth * 1.5) / AppearanceNumber.windowBorderWidth.standard,
        );
        this.pageCorner = $derived(
            this.appearance.isBorderless
                ? 0
                : Math.max(0, (this.cornerless ? 13 : 16 - this.appearance.windowBorderWidth) - this.pageSeam),
        );
        this.topAddress = $derived(this.appearance.addressBarPlacement.showsBarInPageCards);
        this.sidebarMorph = windowSidebar.morph;
        const layout = this;
        new ChromeLook(
            SpacePager.shared,
            {
                get element() {
                    return layout.windowRoot;
                },
                get spaces() {
                    return (source.session.coreVersion, source.spaces);
                },
            },
            opened.paints,
        );
        const restored = untrack(() => ({
            presented: SidebarLayoutStore.shared.initialIsPresented(source.session.windowId),
            width: SidebarLayoutStore.shared.initialWidth(source.session.windowId),
        }));
        this.sidebar = $state(restored.presented ? SidebarPresentation.docked : SidebarPresentation.collapsed);
        this.sidebarWidth = $state(restored.width);
        this.committedWidth = restored.width;
        this.presentedBefore = restored.presented;
        $effect(() => {
            const presented = this.sidebar.isDocked;
            untrack(() => this.commitSidebarPresentation(presented));
        });
    }

    // #endregion

    // #region Actions - Window chrome

    /** Applies the Space's foreground tone and current frame and sidebar placement. */
    public windowClass(space: SpaceState): string {
        const { shell, paints } = this.source.session;
        return `browser-window ${shell ? "with-title-bar" : ""} ${paints.toneOf(space).readsLight ? "reads-light" : "reads-dark"} sidebar-${this.sidebar.name}${this.cornerless ? " cornerless" : ""}`;
    }

    /** Takes the device's chosen accent, or the Space's own when no override is set. */
    public chromeAccent(space: SpaceState): string {
        return this.customAccent ?? BrandColorStyle.css(space.settings.paint.primary);
    }

    /** Shows the dock toggle only on the leading card while the sidebar is away from its dock. */
    public showsDockButton(leading: boolean): boolean {
        return leading && !this.sidebar.isDocked;
    }

    /** Speaks the name of the split card whose address bar this is. */
    public splitAddressLabel(tab: TabState | undefined): string {
        return WindowChromeLayout.text.format(WindowChromeLabel.splitPageBar.text, [
            tab?.displayTitle ?? PeekLabel.unnamedSource.text,
        ]);
    }

    // #endregion

    // #region Actions - Sidebar placement

    /** Floats a docked sidebar, or docks a floating one. */
    public toggleDock(): void {
        this.sidebarMorph.current?.toggle();
    }

    /** Gives the sidebar the placement reached by its animation. */
    public showSidebar(next: SidebarPresentation): void {
        this.sidebar = next;
    }

    /** Updates the width while the resize handle moves. */
    public resizeSidebar(width: number): void {
        this.sidebarWidth = width;
    }

    /** Saves the width once the person releases the resize handle. */
    public commitSidebarWidth(width: number): void {
        if (width === this.committedWidth) return;
        this.committedWidth = width;
        SidebarLayoutStore.shared.capture(this.source.session.windowId, { width });
    }

    /** Keeps the docked state on this device once it changes. */
    private commitSidebarPresentation(presented: boolean): void {
        if (presented === this.presentedBefore) return;
        this.presentedBefore = presented;
        SidebarLayoutStore.shared.capture(this.source.session.windowId, { isPresented: presented });
    }

    // #endregion
}
