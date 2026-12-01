import { untrack } from "svelte";

import {
    type AddressLines,
    ArchiveTransientPage,
    AssignOfferedWindow,
    type CommandContext,
    CompleteOfferedWindow,
    InterfaceLayoutDirection,
    MovePage,
    MovePageToWindow,
    Navigate,
    OpenQuickWindowPage,
    PagePhase,
    type PageState,
    PeekDestinationMenu,
    PeekLabel,
    PromoteTransientPage,
    readEnginePresentation,
    ReleaseQuickWindowPage,
    RememberQuickWindowSpace,
    type SpaceState,
    SpaceWell,
    TabPlacement,
    TextFormat,
    WireReader,
} from "@crest/contracts";
import { CoreRejection, type ShellCloseReason, type ShellFrame, type ShellTransport } from "@crest/core-client";

import { BrandColorStyle } from "../appearance/BrandColorStyle";
import { Browsing } from "../core/Browsing";
import type { Session } from "../Session";
import { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import type { MenuLayer } from "../shell/ContextMenu/MenuLayer.svelte";
import { DocumentFocus } from "../shell/DocumentFocus";
import { EmbeddedPageSurfaces } from "../shell/EmbeddedPageSurfaces";
import { PageExports } from "../shell/PageExports";
import { PopupWindowPresentation } from "../shell/PopupWindowPresentation.svelte";
import { ReaderModeControl } from "../shell/ReaderMode/ReaderModeControl";
import { WindowReaderMode } from "../shell/ReaderMode/WindowReaderMode.svelte";
import { WindowFrameState } from "../shell/WindowFrameState";
import { QuickWindowActionPerformer } from "./QuickWindowActionPerformer";
import { QuickWindowPalette } from "./QuickWindowPalette.svelte";
import type { QuickWindowRequest } from "./QuickWindowRequest";
import { QuickWindowShortcuts } from "./QuickWindowShortcuts.svelte";
import { TransientActivityClock } from "./TransientActivityClock";

// #region Types

/** How a Quick Window closes: whether its page goes to the archive, and whether the app a link came from gets the focus back. */
interface QuickWindowClose {
    readonly archives: boolean;
    readonly returnsFocus: boolean;
}

// #endregion

/**
 * A Quick Window, as the Mac's `BrowserQuickWindowModel`: one page of a Space
 * in a compact window beside the browser window it came from. Its bar holds
 * the page's navigation, its address, which edits in the palette, and Open In,
 * which keeps the page as a tab of a Space. Closing it files the page in the
 * Space's archive, as does going unused for as long as the person's archive
 * policy allows; a page that closes itself, as a sign-in window's does once
 * it is done, closes it and keeps nothing. The window is no window of the
 * core's: its commands and menus speak for its own page, under the identity
 * the shell gives it.
 */
export class QuickWindowModel {
    // #region Static Variables

    /** What Open In names where the page is private browsing's, whose Space this window's read model doesn't hold. */
    public static readonly privateBrowsing = "Private Browsing";

    private static readonly text = TextFormat.shared;
    private static readonly handoffTimeout = 10_000;

    // #endregion

    // #region Variables

    public readonly session: Session;
    public readonly request: QuickWindowRequest;
    public readonly shell: ShellTransport;
    public readonly browsing: Browsing;

    /** Menus the core answers for this window, such as Open In's Spaces. */
    public readonly menus: CoreMenuPresenter;

    /** The palette its address edits in. */
    public readonly palette: QuickWindowPalette;

    public readonly reader: WindowReaderMode;

    public readonly readerControl = $derived.by(() =>
        this.pageId ? new ReaderModeControl(this.session, this, this.pageId) : null,
    );

    private readonly clock: TransientActivityClock;
    public pageHost: HTMLElement | undefined;
    private closing = false;
    private promoted = false;
    private promoting = $state(false);
    private attachingAdoptedPage = false;
    private ownedPageId: string | null = null;

    /** The window's page: the one the core adopted for a popup, or one of its own once it has opened. */
    public pageId = $state<string | null>(null);

    /** The Space the window browses. */
    public readonly spaceId: string;

    /** The Space, once this window's read model holds it; a private page's never is. */
    public readonly space: SpaceState | null = $derived.by(
        () => this.session.state.workspaces.get(this.request.workspaceId)?.spaces.get(this.spaceId) ?? null,
    );

    public readonly page: PageState | null = $derived.by(() =>
        this.pageId ? (this.session.state.pages.get(this.pageId) ?? null) : null,
    );

    /** The page this Quick Window still shows, until it becomes a tab. */
    public readonly livePageIds = $derived(new Set(this.page?.tabId === null ? [this.page.id] : []));

    private readonly backdrop: readonly SpaceState[] = $derived(this.space ? [this.space] : []);

    /** A page that closed itself, or that its engine closed, which takes the window with it. */
    private readonly pageGone: boolean = $derived.by(() => {
        const pageId = this.pageId ?? this.request.pageId;
        if (!pageId) return false;
        const state = this.session.state;
        return state.closedTransientPages.has(pageId) || !state.pages.has(pageId);
    });

    /** The window's frame, whose active state holds the archive's wait. */
    public get frame(): ShellFrame {
        return WindowFrameState.frameOf(this.shell);
    }

    public get address(): string {
        const live = this.page?.live;
        return live?.address ?? live?.url ?? "";
    }

    public get displayAddress(): AddressLines | null {
        return this.page?.live.displayAddress ?? null;
    }

    public get secure(): boolean {
        return this.page?.live.security.isSecure ?? false;
    }

    public get loading(): boolean {
        return this.page?.live.isLoading ?? false;
    }

    /** Whether the window's text reads light over its Space's colours, or over the window's own without one. */
    public get readsLight(): boolean {
        const space = this.space;
        return space ? this.session.paints.toneOf(space).readsLight : !this.session.appearance.readsDark;
    }

    /** The Space's accent, which fills the address while the page loads; none without the Space. */
    public get accent(): string | undefined {
        const space = this.space;
        return space ? BrandColorStyle.css(this.session.paints.of(space).primary) : undefined;
    }

    /** The Space's background, which tints Open In as it tints a Peek's; none without the Space. */
    public get destinationTint(): string | undefined {
        const well = this.space?.settings.paint.wells[SpaceWell.background.slot];
        return well ? BrandColorStyle.css(well.picked.colors[0]) : undefined;
    }

    /** Whether Open In's text reads light over its tint. */
    public get destinationReadsLight(): boolean {
        return this.space?.settings.paint.wells[SpaceWell.background.slot]?.textTone.readsLight ?? false;
    }

    /** The Space, as the window's backdrop draws it, or none without it. */
    public get backdropSpaces(): readonly SpaceState[] {
        return this.backdrop;
    }

    /** What Open In names: the Space the page would be kept in. */
    public get destination(): string {
        return this.space?.settings.name ?? QuickWindowModel.privateBrowsing;
    }

    /** Open In's help, naming the Space. */
    public get destinationHelp(): string {
        return QuickWindowModel.text.format(PeekLabel.openInSpace.text, [this.destination]);
    }

    /** Whether Open In may keep the page: it has one, and it isn't being kept already. */
    public get canKeep(): boolean {
        return this.page !== null && !this.promoting;
    }

    // #endregion

    // #region Constructors

    /** Opens the window over `session`, whose `quick` request it shows; make it while the window's component initializes. */
    public constructor(session: Session, menuLayer: MenuLayer) {
        const request = session.quick;
        const shell = session.shell;
        // Boot opens a Quick Window's session only with its request and inside Crest's shell.
        if (!request || !shell) throw new Error("A Quick Window opens only inside Crest, with what it shows.");
        this.session = session;
        this.request = request;
        this.shell = shell;
        this.spaceId = request.spaceId;
        this.browsing = new Browsing(session);
        this.menus = new CoreMenuPresenter(session, this, menuLayer);
        this.palette = new QuickWindowPalette(this);
        this.reader = new WindowReaderMode(session, this);
        this.clock = new TransientActivityClock(() => void this.close({ archives: true, returnsFocus: false }));
        $effect(() => this.clock.follow(this.session.state.links?.archivePolicy.lifetime ?? null));
        $effect(() => this.clock.use(this.frame.active));
        $effect(() => {
            void this.page?.live.url;
            untrack(() => this.clock.recordActivity());
        });
        $effect(() => () => this.clock.stop());
        $effect(() => untrack(() => this.start()));
        $effect(() => this.followAdoption());
        $effect(() => {
            if (this.pageGone)
                untrack(() => void this.finishClose({ archives: false, returnsFocus: this.frame.active }));
        });
        // A window this window's page asks for opens as another Quick Window, over this one.
        new PopupWindowPresentation(session, (sourcePageId) => sourcePageId === this.pageId);
        const performer = new QuickWindowActionPerformer(this);
        $effect(() => session.state.platformActions.attach(session.shellWindowId, performer, new DocumentFocus()));
        new QuickWindowShortcuts(this);
    }

    // #endregion

    // #region Actions - Opening

    /** Hears the window's close, and opens its page unless the core adopted one for it. */
    private start(): () => void {
        const closeRequested: NonNullable<ShellTransport["onCloseRequested"]> = (_last, _stack, _pages, reason) =>
            this.closeRequested(reason);
        this.shell.onCloseRequested = closeRequested;
        this.shell.onPresentation = (bytes) => {
            const presentation = readEnginePresentation(new WireReader(bytes));
            this.reader.respond(presentation);
            PageExports.shared.respond(presentation);
        };
        if (!this.request.pageId) void this.openOwnPage();
        return (): void => {
            if (this.shell.onCloseRequested === closeRequested) this.shell.onCloseRequested = undefined;
            this.shell.onPresentation = undefined;
        };
    }

    private followAdoption(): void {
        const pageId = this.request.pageId;
        if (!pageId || this.attachingAdoptedPage) return;
        const state = this.session.state;
        if (!state.adoptedWindows.has(pageId) || state.pages.get(pageId)?.phase !== PagePhase.live) return;
        this.attachingAdoptedPage = true;
        untrack(() => void this.takeAdoptedPage(pageId));
    }

    private async takeAdoptedPage(pageId: string): Promise<void> {
        const { core, shellWindowId } = this.session;
        const signal = AbortSignal.timeout(QuickWindowModel.handoffTimeout);
        try {
            if (!core.state.adoptedWindows.get(pageId)?.shellWindowId)
                await core.send(AssignOfferedWindow({ pageId, shellWindowId }), signal);
            if (core.state.adoptedWindows.get(pageId)?.shellWindowId === shellWindowId) {
                this.ownedPageId = pageId;
                if (this.closing) {
                    await this.release(pageId);
                    return;
                }
                if (await core.request(MovePageToWindow({ pageId, windowId: shellWindowId }), signal)) {
                    if (this.closing) return;
                    await core.send(CompleteOfferedWindow({ pageId, shellWindowId }), signal);
                    const surface = await EmbeddedPageSurfaces.shared.pageContentId(this.session, pageId, signal);
                    if (this.closing) return;
                    if (surface) {
                        this.pageId = pageId;
                        return;
                    }
                }
            }
        } catch {
            // The claim may have succeeded even if its reply was lost.
            if (!this.ownedPageId) void this.release(pageId);
        }
        await this.close({ archives: false, returnsFocus: false });
    }

    /** Opens the window's own page, which loads what the person asked for, or starts in its address when empty. */
    private async openOwnPage(): Promise<void> {
        const { core, workspaceId, windowId, shellWindowId } = this.session;
        const restoresPage = core.state.pages.has(shellWindowId);
        this.ownedPageId = shellWindowId;
        try {
            await core.send(
                OpenQuickWindowPage({ shellWindowId, workspaceId, spaceId: this.spaceId, windowId }),
                AbortSignal.timeout(QuickWindowModel.handoffTimeout),
            );
        } catch {
            await this.close({ archives: false, returnsFocus: this.frame.active });
            return;
        }
        if (this.closing) {
            await this.release(shellWindowId);
            return;
        }
        this.pageId = shellWindowId;
        if (restoresPage) return;
        const input = this.request.input;
        if (input) {
            void core.send(Navigate({ pageId: shellWindowId, input })).catch(() => undefined);
            return;
        }
        // An empty Quick Window starts in its address, as the Mac's focuses its field.
        requestAnimationFrame(() => this.palette.toggle());
    }

    /** Opens an empty Quick Window beside this one, in its Space, as the Mac's `openQuickWindowBesideKeyQuickWindow`. */
    public openBeside(spaceId: string | null): void {
        void this.request.emptied(spaceId ?? this.spaceId).open(this.shell);
    }

    // #endregion

    // #region Actions - Activity

    /** The person worked the window, which restarts the archive's wait. */
    public recordActivity(): void {
        this.clock.recordActivity();
    }

    // #endregion

    // #region Actions - Commands

    /** The context of a command run in the window now, which names its own window and page. */
    public current(): CommandContext {
        return this.forPage(this.pageId);
    }

    /** The context for a control bound to the Quick Window's page. */
    public forPage(pageId: string | null): CommandContext {
        const page = pageId ? this.session.state.pages.get(pageId) : undefined;
        const hasDocument = !!page && page.live.url !== null;
        const reader = this.reader.state(pageId);
        return {
            windowId: this.session.shellWindowId,
            pageId,
            layoutDirection: document.documentElement.matches(":dir(rtl)")
                ? InterfaceLayoutDirection.rightToLeft
                : InterfaceLayoutDirection.leftToRight,
            pageFacts: {
                hasDocument,
                currentZoom: null,
                canToggleReaderMode: reader.canToggle,
                isReaderModeActive: reader.isActive,
                canFindAgain: false,
                canSearchUtility: false,
                hasDeveloperViewport: false,
                isDeveloperModeEnabled: false,
                canCapture: false,
                canOpenNextExtension: false,
                canAddToHomeScreen: false,
                canHideToolbar: false,
            },
            selectionRevision: null,
        };
    }

    /** Gives the keyboard back to the Quick Window's embedded page. */
    public focusPage(): void {
        this.pageHost?.querySelector<HTMLEmbedElement>(".page-frame")?.focus();
    }

    /** Asks the window to close, as its button and Alt+F4 do. */
    public requestClose(): void {
        void this.shell.window("requestClose");
    }

    // #endregion

    // #region Actions - Keeping

    /** Keeps the page as a tab of the Space the window browses, as Open In does. */
    public keepHere(): void {
        void this.keep(this.spaceId);
    }

    /** Opens the core's list of Spaces the page may be kept in, below Open In's chevron. */
    public chooseDestination(button: HTMLElement): void {
        this.recordActivity();
        this.menus.openBelow(button, PeekDestinationMenu({ workspaceId: this.request.workspaceId }), 4);
    }

    /**
     * Keeps the page as a tab of `spaceId`, which the browser window then
     * shows, as the Mac's `promote`: the tab takes the live page where it
     * can, or loads it afresh. The window closes, keeping nothing more, and
     * a page kept in another Space remembers that Space for its site.
     */
    public async keep(spaceId: string): Promise<void> {
        const pageId = this.pageId;
        if (!pageId || this.promoting || this.closing) return;
        this.promoting = true;
        const { core, windowId } = this.session;
        const workspaceId = this.request.workspaceId;
        const url = this.page?.live.url ?? null;
        try {
            await core.send(
                PromoteTransientPage({ workspaceId, windowId, pageId, spaceId, placement: TabPlacement.current }),
            );
            const outcome = core.state.promotedTransientPages.get(pageId);
            if (!outcome) return;
            this.promoted = true;
            if (spaceId !== this.request.spaceId && url && core.state.links?.remembersSpaceBySite) {
                void core.send(RememberQuickWindowSpace({ url, spaceId })).catch(() => undefined);
            }
            if (outcome.adoptsPage) {
                const moved = await this.moveToTab(pageId, workspaceId, spaceId, outcome.tabId, windowId);
                if (moved) {
                    this.ownedPageId = null;
                    this.pageId = null;
                }
            }
            void this.shell.focusWindow(windowId.toUpperCase()).catch(() => undefined);
            await this.finishClose({ archives: false, returnsFocus: false });
        } catch (error) {
            // A refused promotion leaves the window as it was.
            if (!(error instanceof CoreRejection)) throw error;
        } finally {
            this.promoting = false;
            if (!this.closing) {
                this.clock.recordActivity();
                if (this.pageGone) await this.close({ archives: false, returnsFocus: this.frame.active });
            }
        }
    }

    private async moveToTab(
        pageId: string,
        workspaceId: string,
        spaceId: string,
        tabId: string,
        windowId: string,
    ): Promise<boolean> {
        const { core } = this.session;
        const signal = AbortSignal.timeout(QuickWindowModel.handoffTimeout);
        try {
            if (!(await core.request(MovePageToWindow({ pageId, windowId }), signal))) return false;
            await core.send(MovePage({ pageId, workspaceId, spaceId, tabId, windowId }), signal);
            return true;
        } catch {
            return false;
        }
    }

    // #endregion

    // #region Actions - Closing

    /** A person's close keeps the page in the archive and returns focus to the source app. */
    private closeRequested(reason: ShellCloseReason): void {
        if (this.promoting && reason.asksPerson) {
            void this.shell.cancelClose().catch(() => undefined);
            return;
        }
        const keepsInArchive = !this.promoted && !this.promoting;
        void this.finishClose({
            archives: keepsInArchive,
            returnsFocus: reason.asksPerson && keepsInArchive && this.frame.active,
        });
    }

    /**
     * Closes the window: its page goes to the archive when `archives`, as the
     * Mac's `releaseForDismissal` files it, then goes. A window another app's
     * link opened gives that app the focus back when `returnsFocus`.
     */
    private async close(how: QuickWindowClose): Promise<void> {
        if (this.promoting) return;
        await this.finishClose(how);
    }

    private async finishClose(how: QuickWindowClose): Promise<void> {
        if (this.closing) return;
        this.closing = true;
        this.session.closing.current = true;
        this.clock.stop();
        const { core, shellWindowId } = this.session;
        const offered = this.request.pageId;
        const claimed = offered && core.state.adoptedWindows.get(offered)?.shellWindowId === shellWindowId;
        const pageId = this.ownedPageId ?? (claimed ? offered : null);
        if (pageId) {
            // Native dispatches run in order, even if an intent's reply never returns.
            if (how.archives)
                void core
                    .send(
                        ArchiveTransientPage({ workspaceId: this.request.workspaceId, pageId, spaceId: this.spaceId }),
                    )
                    .catch(() => undefined);
            void this.release(pageId);
        }
        await this.shell.close({ returnsFocus: how.returnsFocus }).catch(() => undefined);
    }

    private async release(pageId: string): Promise<void> {
        const { core, shellWindowId } = this.session;
        await core.send(ReleaseQuickWindowPage({ pageId, shellWindowId })).catch(() => undefined);
    }

    // #endregion
}
