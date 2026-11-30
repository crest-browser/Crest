import { untrack } from "svelte";

import type { ShortcutBinding } from "@crest/contracts";

import { Browsing } from "../core/Browsing";
import { Downloads } from "../Downloads.svelte";
import { extensions } from "../extensions";
import type { WindowPalette } from "../palette/WindowPalette.svelte";
import type { Session } from "../Session";
import { WindowSettings } from "../settings/WindowSettings";
import { SetupLauncher } from "../setup/SetupLauncher.svelte";
import { SpaceQuestions } from "../spaces/SpaceQuestions.svelte";
import { RecentTabHold } from "../switcher/RecentTabHold.svelte";
import type { TabPictures } from "../switcher/TabPictures";
import { coreState } from "../use-core";
import { UtilityPresentation } from "../utilities/UtilityPresentation.svelte";
import { WindowClipboard } from "../WindowClipboard";
import { CoreMenuPresenter } from "./ContextMenu/CoreMenuPresenter";
import type { MenuLayer } from "./ContextMenu/MenuLayer.svelte";
import { HeldModifiers } from "./HeldModifiers.svelte";
import { HostPages } from "./HostPages";
import { HostWindow } from "./HostWindow";
import { PageZoom } from "./PageZoom";
import { WindowPrompts } from "./prompts/WindowPrompts.svelte";
import { WindowQuestions } from "./questions/WindowQuestions.svelte";
import { SidebarMenus } from "./Sidebar/SidebarMenus";
import { WindowSidebar } from "./Sidebar/WindowSidebar.svelte";
import type { CardHost } from "./SpaceCardModel.svelte";
import { WindowActionPerformer } from "./WindowActionPerformer.svelte";
import { WindowCardFocus } from "./WindowCardFocus";
import { WindowChromeLayout } from "./WindowChromeLayout.svelte";
import { WindowCommandContext } from "./WindowCommandContext";
import { WindowCommands } from "./WindowCommands";
import { WindowContents } from "./WindowContents.svelte";
import { WindowEngineReports } from "./WindowEngineReports.svelte";
import { WindowFindPages } from "./WindowFindPages.svelte";
import { WindowLayers } from "./WindowLayers";
import { WindowPagePictures } from "./WindowPagePictures.svelte";
import { WindowPeek } from "./WindowPeek.svelte";
import { WindowShortcuts } from "./WindowShortcuts.svelte";
import { WindowSpaceState } from "./WindowSpaceState.svelte";

// #region Types

/** The parent supplies the active window and its menu layer. */
export interface BrowserWindowSource {
    readonly session: Session;
    readonly menuLayer: MenuLayer;
}

// #endregion

/** Composes one desktop browser window and supplies the objects its cards share. */
export class BrowserWindowModel implements CardHost {
    // #region Static Variables

    /** Shared while the core has yet to publish shortcut bindings. */
    private static readonly noBindings: readonly ShortcutBinding[] = [];

    // #endregion

    // #region Variables

    /** The active window supplied by the parent. */
    private readonly source: BrowserWindowSource;

    /** The window's entry count, read by each card. */
    private readonly contents: WindowContents;

    /** The core's assigned shortcuts, once published. */
    public readonly currentBindings: readonly ShortcutBinding[] | undefined;

    /** Navigation of the page each address and tool strip shows. */
    public readonly browsing: Browsing;

    /** The window's downloads. */
    public readonly downloads: Downloads;

    /** Questions asked in this window. */
    public readonly windowQuestions: WindowQuestions;

    /** What the sidebar presents and how it moves. */
    public readonly windowSidebar: WindowSidebar;

    /** Utility lists opened by this window. */
    public readonly utilities: UtilityPresentation;

    /** The window's Peek and its page. */
    public readonly windowPeek: WindowPeek;

    /** The window's recent-tab switcher. */
    public readonly recentTabs: RecentTabHold;

    /** The find sessions owned by this window. */
    public readonly finds: WindowFindPages;

    /** Questions about the Spaces the window shows. */
    public readonly spaceQuestions: SpaceQuestions;

    /** Commands shared by the cards, the keyboard, and the menus. */
    public readonly commands: WindowCommands;

    /** The command and address palette owned by the window. */
    public readonly palette: WindowPalette;

    /** Menus answered by the core for this window. */
    public readonly menus: CoreMenuPresenter;

    /** Menus whose anchor is in the sidebar. */
    public readonly sidebarMenus: SidebarMenus;

    /** The Spaces and cards drawn from the core window. */
    public readonly projection: WindowSpaceState;

    /** Pictures of tabs shown by the window. */
    public readonly pictures: TabPictures;

    /** The window frame, sidebar placement and page geometry. */
    public readonly layout: WindowChromeLayout;

    /** The layer this window supplied to its cards and menu presenters at opening. */
    public readonly menuLayer: MenuLayer;

    /** Keyboard and pointer focus between the cards and address field. */
    public readonly focus: WindowCardFocus;

    /** Visibility shared between the window overlays. */
    public readonly layers: WindowLayers;

    /** The window and workspace the parent currently supplies. */
    public get session(): Session {
        return this.source.session;
    }

    /** Tabs whose pages their cards have asked to open. */
    public get opening(): CardHost["opening"] {
        return this.projection.opening;
    }

    /** Pages whose cards have asked for their first navigation. */
    public get loading(): CardHost["loading"] {
        return this.projection.loading;
    }

    /** Whether a newly entered Space is opening its Start Page. */
    public get entering(): CardHost["entering"] {
        return this.projection.enteringSpace;
    }

    /** Whether a tab is taking a Peek’s page. */
    public get adopting(): CardHost["adopting"] {
        return this.windowPeek.adopting;
    }

    /** The number of completed Space entries. */
    public get entries(): number {
        return this.contents.entryCount;
    }

    /** Shortcut labels available to the palette and cards. */
    public get bindings(): readonly ShortcutBinding[] {
        return this.currentBindings ?? BrowserWindowModel.noBindings;
    }

    /** Whether the palette covers the cards. */
    public get obscured(): boolean {
        return this.palette.isOpen;
    }

    /** Whether the workspace is private. */
    public get isPrivate(): boolean {
        return this.projection.isPrivate;
    }

    /** Where the palette hands focus back on the Start Page. */
    public get startPageFocus(): CardHost["startPageFocus"] {
        return this.palette.startPageFocus;
    }

    /** The live page surfaces owned by the shown cards. */
    public get livePageIds(): ReadonlySet<string> {
        return this.projection.livePageIds;
    }

    /** The workspace’s Spaces in pager order. */
    public get spaces(): CardHost["spaces"] {
        return this.projection.spaces;
    }

    /** Downloads from the core read model, which drive the flights. */
    public get liveDownloads(): Session["core"]["state"]["downloads"] {
        return coreState(this.session).downloads;
    }

    // #endregion

    // #region Constructors

    /** Opens the window parts in the order their contexts and commands need them. */
    public constructor(source: BrowserWindowSource) {
        this.source = source;
        this.browsing = $derived(new Browsing(this.session));
        const opened = untrack(() => source.session);
        const downloads = new Downloads(opened);
        const contents = new WindowContents(opened);
        const clipboard = new WindowClipboard(opened.shell);
        const modifiers = new HeldModifiers();
        const windowQuestions = new WindowQuestions(opened);
        const windowSidebar = new WindowSidebar(opened, contents, modifiers, windowQuestions);
        const utilities = new UtilityPresentation(opened);
        const windowSettings = new WindowSettings(opened, contents);
        const windowPeek = new WindowPeek(opened, contents);
        const recentTabs = new RecentTabHold(opened);
        const pageFinds = new WindowFindPages(opened);
        const pageZoom = new PageZoom(opened.core);
        const spaceQuestions = new SpaceQuestions(opened, windowQuestions);
        new WindowPrompts(opened, windowQuestions, downloads);
        const commandContext = new WindowCommandContext(
            opened,
            contents,
            windowPeek,
            windowSidebar,
            utilities,
            pageFinds,
            pageZoom,
        );
        const commands = new WindowCommands(
            opened,
            contents,
            commandContext,
            windowPeek,
            windowSettings,
            recentTabs,
            clipboard,
            modifiers,
        );
        const palette = commands.palette;
        const windowMenus = new CoreMenuPresenter(
            opened,
            commandContext,
            untrack(() => source.menuLayer),
        );
        const sidebarMenus = new SidebarMenus(opened, windowSidebar, windowMenus);
        new WindowShortcuts(
            opened,
            commands,
            palette,
            windowPeek,
            recentTabs,
            untrack(() => source.menuLayer),
        );
        new WindowActionPerformer(opened, {
            window: new HostWindow(opened.shell),
            pages: new HostPages(opened, contents, pageFinds),
            zoom: pageZoom,
            sidebar: windowSidebar,
            palette,
            utilities,
            settings: windowSettings,
            setup: SetupLauncher.shared,
            spaces: spaceQuestions,
            peek: windowPeek,
            downloads,
            extensions,
            clipboard,
        });
        const projection = new WindowSpaceState(source, opened, contents, spaceQuestions);
        const { pictures } = new WindowPagePictures(projection);
        this.currentBindings = $derived(coreState(this.session).shortcuts?.bindings);

        const layout = new WindowChromeLayout(opened, projection, windowSidebar);
        new WindowEngineReports(projection, pageFinds, windowPeek, pictures);

        this.downloads = downloads;
        this.contents = contents;
        this.windowQuestions = windowQuestions;
        this.windowSidebar = windowSidebar;
        this.utilities = utilities;
        this.windowPeek = windowPeek;
        this.recentTabs = recentTabs;
        this.spaceQuestions = spaceQuestions;
        this.commands = commands;
        this.palette = palette;
        this.sidebarMenus = sidebarMenus;
        this.projection = projection;
        this.pictures = pictures;
        this.layout = layout;
        this.menuLayer = untrack(() => source.menuLayer);
        this.finds = pageFinds;
        this.menus = windowMenus;
        this.focus = new WindowCardFocus(projection, palette);
        this.layers = new WindowLayers(
            projection,
            layout,
            windowSidebar,
            windowQuestions,
            palette,
            recentTabs,
            windowPeek,
            pictures,
        );
    }

    // #endregion
}
