import { untrack } from "svelte";
import { innerWidth } from "svelte/reactivity/window";

import {
    DesignLayout,
    DesignOpacity,
    DesignSpacing,
    type RecentTabItem,
    RecentTabLabel,
    type SpaceState,
    type TabState,
    TextFormat,
} from "@crest/contracts";
import { motion } from "@crest/design";

import type { PresenceOptions } from "../animation/MotionTypes";
import { Timed } from "../animation/Timed";
import type { Session } from "../Session";
import { RecentTabHighlight } from "./RecentTabHighlight";
import type { RecentTabHold } from "./RecentTabHold.svelte";
import type { TabPictures } from "./TabPictures";

// #region Types

/** The window's read model and the list it holds. */
export interface RecentTabPanelProps {
    readonly session: Session;
    readonly spaces: readonly SpaceState[];
    readonly pagesByTab: ReadonlyMap<string, string>;
    readonly pictures: TabPictures;
    readonly hold: RecentTabHold;
}

// #endregion

/** How the recent tabs the window holds look, as the Mac's RecentTabSwitcherModel says. */
export class RecentTabPanel {
    // #region Static Variables

    private static readonly text = TextFormat.shared;

    // #endregion

    // #region Variables

    private readonly window: RecentTabPanelProps;
    private readonly highlightMotion = new RecentTabHighlight();
    public ring = $state<HTMLElement>();
    private readonly index: number;
    private pointer: { x: number; y: number; moved: boolean } | null;
    private readonly tabsById: ReadonlyMap<string, TabState>;
    private readonly spacesById: ReadonlyMap<string, SpaceState>;
    /** The core's items, in the order the panel reads and draws them. */
    public readonly list: readonly RecentTabItem[];

    private readonly mixesSpaces: boolean;
    private readonly spokenTitles: readonly string[];
    private readonly widths: readonly number[];
    private readonly naturalWidth: number;
    private readonly scale: number;

    /** Whether the held panel can show now. */
    public readonly isOpen: boolean;

    /** Whether the panel has a card to highlight. */
    public readonly hasCards: boolean;

    /** The panel width after it fits to the window. */
    public readonly width: number;

    /** The panel height after it fits to the window. */
    public readonly height: number;

    /** The CSS scale, when the panel needs to fit the window. */
    public readonly scaleTransform: string | undefined;

    /** What assistive technologies announce when the highlight changes. */
    public readonly announcement: string;

    /** The layer fades as BrowserRecentTabsLayer does, and snaps with Reduce Motion. */
    public get presence(): PresenceOptions {
        return {
            pose: { opacity: 0 },
            timing: { ...motion.hover, duration: Timed.reducesMotion() ? 0 : motion.hover.duration },
        };
    }

    // #endregion

    // #region Constructors

    /** Draws the list the window holds while this panel is mounted. */
    public constructor(window: RecentTabPanelProps) {
        this.window = window;
        this.pointer = null;
        this.index = $derived(this.window.hold.tabs?.highlighted ?? 0);
        this.tabsById = $derived(
            new Map(this.window.spaces.flatMap((space) => space.tabs.map((tab) => [tab.id, tab] as const))),
        );
        this.spacesById = $derived(new Map(this.window.spaces.map((space) => [space.id, space])));
        this.list = $derived(this.window.hold.tabs?.items ?? []);
        this.mixesSpaces = $derived(new Set(this.list.map((item) => item.spaceId)).size > 1);
        this.spokenTitles = $derived(this.list.map((item, index) => this.label(item, index)));
        this.widths = $derived(this.list.map((item) => this.cardWidth(item.tabIds.length)));
        this.naturalWidth = $derived(
            this.widths.reduce((sum, width) => sum + width, 0) +
                DesignSpacing.small.points * Math.max(this.widths.length - 1, 0) +
                DesignSpacing.large.points * 2,
        );
        this.scale = $derived(
            Math.min(
                1,
                Math.max(0, (innerWidth.current ?? globalThis.innerWidth) - DesignSpacing.large.points * 2) /
                    Math.max(this.naturalWidth, 1),
            ),
        );
        this.isOpen = $derived(this.window.hold.isShown);
        this.hasCards = $derived(this.widths.length > 0);
        this.width = $derived(this.naturalWidth * this.scale);
        this.height = $derived(
            (DesignLayout.recentTabThumbnailHeight.points +
                DesignLayout.recentTabTitleHeight.points +
                DesignSpacing.small.points * 3 +
                DesignSpacing.large.points * 2) *
                this.scale,
        );
        this.scaleTransform = $derived(this.scale < 1 ? `scale(${this.scale})` : undefined);
        this.announcement = $derived(this.isOpen ? this.spoken(this.index) : "");
        $effect(() => {
            const width = this.widths[this.index] ?? this.cardWidth(1);
            this.highlightMotion.move(this.ring, this.offset(this.index), width / this.cardWidth(1));
        });
        $effect(() => {
            if (this.isOpen) untrack(() => this.pictureShownTabs());
        });
    }

    // #endregion

    // #region Actions - Pointer

    /** Switches to the card pressed. */
    public choose(index: number): void {
        this.window.hold.highlight(index, true);
    }

    /** An outside press dismisses the panel and goes no further. */
    public dismissFromPointer(event: PointerEvent): void {
        event.preventDefault();
        this.window.hold.lostKeys();
    }

    /** Tracks the card under the pointer once the pointer moves from its resting point. */
    public pointed(event: PointerEvent, index: number): void {
        const resting = this.pointer;
        if (!resting) {
            this.pointer = { x: event.clientX, y: event.clientY, moved: false };
            return;
        }
        if (!resting.moved) resting.moved = Math.hypot(event.clientX - resting.x, event.clientY - resting.y) > 1;
        if (resting.moved && index !== this.index) this.window.hold.highlight(index, false);
    }

    // #endregion

    // #region Actions - Items

    /** Takes a fresh picture of what the window shows, which the first card draws. */
    private pictureShownTabs(): void {
        const item = this.list.at(0);
        if (!item) return;
        const { session, pictures } = this.window;
        for (const tabId of item.tabIds) {
            const pageId = this.window.pagesByTab.get(tabId);
            const page = pageId ? session.core.state.pages.get(pageId) : undefined;
            if (pageId && page?.live.url)
                pictures.capture(session.core, { pageId, tabId, address: page.live.url }, true);
        }
    }

    /** The ID the renderer uses to keep a card stable while the list refreshes. */
    public key(item: RecentTabItem): string {
        return `${item.spaceId}-${item.tabIds.join()}`;
    }

    /** Returns the tab that a card draws for this ID. */
    public tab(tabId: string): TabState | undefined {
        return this.tabsById.get(tabId);
    }

    /** Returns the live page of the tab, if any. */
    public page(tabId: string): string | null {
        return this.window.pagesByTab.get(tabId) ?? null;
    }

    /** Returns the Space badge for the last thumbnail when the list spans Spaces. */
    public badge(item: RecentTabItem, index: number): SpaceState | null {
        return this.mixesSpaces && index === item.tabIds.length - 1
            ? (this.spacesById.get(item.spaceId) ?? null)
            : null;
    }

    /** Whether assistive technologies should announce the card as current. */
    public isHighlighted(index: number): true | undefined {
        return index === this.index || undefined;
    }

    /** The card titles, Space if needed, and position, as read aloud. */
    public spoken(index: number): string {
        return this.spokenTitles[index] ?? "";
    }

    private label(item: RecentTabItem, index: number): string {
        const title = item.tabIds.map((tabId) => this.tab(tabId)?.displayTitle ?? "").join(", ");
        const space = this.mixesSpaces ? this.spacesById.get(item.spaceId)?.settings.name : undefined;
        const position = String(index + 1);
        const count = String(this.list.length);
        return space
            ? RecentTabPanel.text.format(RecentTabLabel.spacePosition, [title, space, position, count])
            : RecentTabPanel.text.format(RecentTabLabel.position, [title, position, count]);
    }

    private offset(index: number): number {
        const widths = this.widths;
        let offset = 0;
        for (let card = 0, count = Math.min(index, widths.length); card < count; card++)
            offset += (widths[card] ?? 0) + DesignSpacing.small.points;
        return offset;
    }

    /** The width of a page thumbnail in a single tab or split card. */
    public pageWidth(count: number): number {
        return count > 1 ? DesignLayout.recentTabSplitWidth.points : DesignLayout.recentTabSingleWidth.points;
    }

    private cardWidth(count: number): number {
        const pages = Math.max(count, 1);
        const small = DesignSpacing.small.points;
        return this.pageWidth(count) * pages + small * (pages - 1) + small * 2;
    }

    /** The tab accent behind its fallback thumbnail. */
    public thumbnailColor(tab: TabState): string | undefined {
        const accent = tab.iconAccent;
        return accent
            ? `rgb(${accent.red * 255} ${accent.green * 255} ${accent.blue * 255} / ${DesignOpacity.prominentStatusSurface.alpha})`
            : undefined;
    }

    // #endregion
}
