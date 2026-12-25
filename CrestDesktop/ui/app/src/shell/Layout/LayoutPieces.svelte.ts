import {
    BrowserCommand,
    type LayoutForm,
    type LayoutPiece,
    type LayoutPieceSizing,
    messageOfRejection,
    type PageState,
    ReorderSpaces,
    SetupLabel,
    type SpaceState,
    type TabState,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Browsing } from "../../core/Browsing";
import type { Downloads } from "../../Downloads.svelte";
import type { Session } from "../../Session";
import { PageStills } from "../../spaces/PageStills";
import { SpaceNavigation } from "../../spaces/SpaceNavigation";
import { SpacePager } from "../../spaces/SpacePager";
import { SpacePagerHeading } from "../../spaces/SpacePagerHeading.svelte";
import { LibraryCornerState } from "../../utilities/Library/LibraryCornerState.svelte";
import type { UtilityPresentation } from "../../utilities/UtilityPresentation.svelte";
import { WindowNotices } from "../../WindowNotices";
import { CommandReadings } from "../CommandReadings.svelte";
import type { CoreMenuPresenter } from "../ContextMenu/CoreMenuPresenter";
import { NavigationButtonsModel } from "../NavigationButtonsModel.svelte";
import type { SidebarMenus } from "../Sidebar/SidebarMenus";
import type { WindowSidebar } from "../Sidebar/WindowSidebar.svelte";
import type { WindowAppMenu } from "../WindowAppMenu.svelte";
import type { WindowChromeLayout } from "../WindowChromeLayout.svelte";
import type { WindowCommands } from "../WindowCommands";
import type { WindowLayers } from "../WindowLayers";
import type { WindowSpaceState } from "../WindowSpaceState.svelte";
import { LayoutItems } from "./LayoutItems";
import type { WindowLayout } from "./WindowLayout.svelte";

// #region Types

/** The window's parts its layout's pieces show and act through. */
export interface LayoutPiecesSource {
    readonly session: Session;
    readonly browsing: Browsing;
    readonly projection: WindowSpaceState;
    readonly layout: WindowLayout;
    readonly chrome: WindowChromeLayout;
    readonly commands: WindowCommands;
    readonly appMenu: WindowAppMenu;
    readonly menus: CoreMenuPresenter;
    readonly utilities: UtilityPresentation;
    readonly sidebar: WindowSidebar;
    readonly sidebarMenus: SidebarMenus;
    readonly layers: WindowLayers;
    readonly downloads: Downloads | null;
}

// #endregion

/**
 * What every piece of the window's layout reads and acts through, wherever
 * the piece stands, as the Mac's `BrowserLayoutPieceContext`. A piece finds
 * the window's parts here, so the side and the bars hold the same controls.
 */
export class LayoutPieces {
    // #region Variables

    private readonly source: LayoutPiecesSource;
    private readonly spaceNavigation: SpaceNavigation;
    private readonly readings: CommandReadings;

    /** The page's history and load, which its buttons share wherever the layout parts them. */
    public readonly navigation: NavigationButtonsModel;

    /** The Library button's corner: its pile of new files, its list and its badge. */
    public readonly corner: LibraryCornerState;

    public get session(): Session {
        return this.source.session;
    }

    public get browsing(): Browsing {
        return this.source.browsing;
    }

    public get projection(): WindowSpaceState {
        return this.source.projection;
    }

    public get layout(): WindowLayout {
        return this.source.layout;
    }

    public get appMenu(): WindowAppMenu {
        return this.source.appMenu;
    }

    public get menus(): CoreMenuPresenter {
        return this.source.menus;
    }

    public get sidebar(): WindowSidebar {
        return this.source.sidebar;
    }

    public get sidebarMenus(): SidebarMenus {
        return this.source.sidebarMenus;
    }

    /** What the tabs' previews show, and whether one may show now. */
    public get previews(): WindowLayers {
        return this.source.layers;
    }

    public get utilities(): UtilityPresentation {
        return this.source.utilities;
    }

    public get downloads(): Downloads | null {
        return this.source.downloads;
    }

    /** The Space the window shows. A window draws its pieces only while it shows one. */
    public get space(): SpaceState {
        const { space } = this.source.projection;
        if (!space) throw new Error("The window's layout is drawn only while the window shows a Space.");
        return space;
    }

    /** The Space the chrome wears over the shown one while the Space pager slides to it. */
    public get worn(): SpaceState {
        return SpacePagerHeading.shared.worn(this.space, this.source.projection.spaces);
    }

    public get page(): PageState | null {
        return this.source.projection.page;
    }

    public get shownTab(): TabState | undefined {
        const { projection } = this.source;
        return projection.tabIn(this.space, projection.shownTabId);
    }

    /** What the pinned extensions show of the page, which they follow. */
    public get extensionPageKey(): string {
        return `${this.page?.live.url ?? ""}|${this.page?.live.title ?? ""}`;
    }

    /** Whether the window's keys act on the tab it shows, rather than on a Peek over it. */
    public get keysActHere(): boolean {
        return this.source.sidebar.pageKeysActOnShownTab;
    }

    /** Whether the Library's button, whose corner lays files and a list by it, stands in the sidebar. */
    public readonly sidebarHoldsLibrary = $derived.by(() => {
        const { side } = this.source.layout;
        return side !== null && LayoutItems.run([...side.parts.head, ...side.parts.foot], BrowserCommand.toggleLibrary);
    });

    /** Whether the Library opens as a sidebar of its own, where no wide side holds the Space's tabs for it to cover. */
    public get libraryStandsAlone(): boolean {
        return this.layout.placement?.stage.libraryStandsAlone ?? false;
    }

    // #endregion

    // #region Constructors

    /** Serves the pieces of the window `source` is the parts of. */
    public constructor(source: LayoutPiecesSource) {
        this.source = source;
        const { browsing, session, projection } = source;
        this.spaceNavigation = new SpaceNavigation(session, SpacePager.shared, PageStills.shared);
        this.readings = new CommandReadings(session, () => source.commands.context.current());
        this.navigation = new NavigationButtonsModel({
            browsing,
            menus: source.menus,
            windowId: session.windowId,
            get page() {
                const { page } = projection;
                return page && !browsing.hides(page) ? page : null;
            },
        });
        this.corner = new LibraryCornerState(session, source.utilities, source.menus, source);
    }

    // #endregion

    // #region Actions - Placing

    /** How the core sizes `piece` where it draws in `form`, or null before it has placed the window. */
    public sizing(piece: LayoutPiece, form: LayoutForm): LayoutPieceSizing | null {
        return (
            this.layout.placement?.sizings.find(
                (sized) => sized.componentId === piece.id && sized.facts.form === form && !sized.facts.isHeld,
            )?.sizing ?? null
        );
    }

    /** Whether the Library's search takes the place of the field `piece` is while the Library is open. */
    public showsSearch(piece: LayoutPiece): boolean {
        return this.layout.placement?.librarySearch === piece.id && this.utilities.surface !== null;
    }

    // #endregion

    // #region Actions - Commands

    /** Whether `command` can run now. */
    public canRun(command: BrowserCommand): boolean {
        const reading = this.readings.of(command);
        return reading !== null && reading.obstacle === null;
    }

    /** Whether what `command` shows is showing, or null where it shows nothing. */
    public isOn(command: BrowserCommand): boolean | null {
        return this.readings.of(command)?.isOn ?? null;
    }

    /** What `command` would do now, in words. */
    public title(command: BrowserCommand): string {
        return this.readings.of(command)?.title ?? command.title;
    }

    /** The symbol a button of `command` draws, which points at the side the sidebar stands on. */
    public symbol(command: BrowserCommand): string {
        const trailing = command.button?.trailingSymbol;
        return trailing && this.source.chrome.appearance.sidebarOnRight ? trailing : command.symbol;
    }

    /** Runs `command` as its keys and the menu do. */
    public run(command: BrowserCommand): void {
        this.source.commands.run(command);
    }

    // #endregion

    // #region Actions - Spaces

    public selectSpace(spaceId: string): void {
        void this.spaceNavigation.show(spaceId).catch(() => undefined);
    }

    /** Commits a reordered Space list, keeping any the window does not list at the end. */
    public reorderSpaces(spaceIds: readonly string[]): void {
        const { core, state, workspaceId } = this.session;
        const included = new Set(spaceIds);
        const others = (state.workspaces.get(workspaceId)?.order ?? []).filter((id) => !included.has(id));
        void core.send(ReorderSpaces({ workspaceId, spaceIds: [...spaceIds, ...others] })).catch((error: unknown) => {
            const message = error instanceof CoreRejection ? messageOfRejection(error.rejection) : null;
            WindowNotices.shared.postFailure(message ?? SetupLabel.unexplained.text);
        });
    }

    /** Opens the menu that moves a Space, where there is another to move it past. */
    public openSpaceMenu(spaceId: string, event: MouseEvent): void {
        if (this.source.projection.spaces.length < 2) return;
        this.source.sidebarMenus.spacePickerCrest(event, spaceId);
    }

    // #endregion
}
