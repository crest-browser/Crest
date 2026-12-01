import {
    AppPreferencesStatics,
    type CommandContext,
    CustomDeveloperViewport,
    DeveloperCaptureMenu,
    DeveloperInspectorChoice,
    DeveloperToolbarVisibility,
    DeveloperToolsMenu,
    DeveloperViewportMenu,
    DeveloperViewportPreset,
    type DeveloperViewportSize,
    EngineCapability,
    MenuCommandChoice,
    Navigate,
    PagePhase,
    type PageState,
    ShortcutCommand,
    type SiteControlAction,
    WorkspaceKind,
} from "@crest/contracts";

import { CoreAnswer } from "../../core/CoreAnswer.svelte";
import type { Session } from "../../Session";
import { WindowNotices } from "../../WindowNotices";
import { CoreMenuPresenter, type MenuCommandContext } from "../ContextMenu/CoreMenuPresenter";
import { PageFullscreen } from "../PageFullscreen";
import type { DeveloperPageState } from "./DeveloperPageState.svelte";
import { DeveloperTools } from "./DeveloperTools";

// #region Types

export interface DeveloperPageSource {
    readonly active: boolean;
    readonly showsFailure: boolean;
}

// #endregion

/** BrowserDeveloperToolbar's controls and the page they belong to. */
export class DeveloperPageModel implements MenuCommandContext {
    // #region Static Variables

    public static readonly label = "Developer Toolbar";
    public static readonly siteSettingsLabel = "Site Settings";
    public static readonly addressLabel = "Developer URL";
    public static readonly addressPlaceholder = "Full URL";
    public static readonly viewportLabel = "Viewport Preview";
    public static readonly toolsLabel = "Developer Tools";
    public static readonly viewportWidthLabel = "Viewport Width";
    public static readonly viewportHeightLabel = "Viewport Height";
    public static readonly applyViewportLabel = "Apply Custom Viewport";

    // #endregion

    // #region Variables

    private readonly source: DeveloperPageSource;
    private readonly commands: { forPage(pageId: string): CommandContext };
    private readonly tools: DeveloperTools;
    private readonly visibility: CoreAnswer<DeveloperToolbarVisibility>;
    private readonly custom: CoreAnswer<CustomDeveloperViewport>;
    private readonly fullscreen: PageFullscreen;

    public readonly session: Session;
    public readonly pageId: string;
    public readonly state: DeveloperPageState;
    public readonly menus: CoreMenuPresenter;
    public url = $state("");
    public width = $state("");
    public height = $state("");
    public viewportAnchor = $state<HTMLButtonElement>();
    public editingViewport = $state(false);
    public siteAnchor = $state<HTMLButtonElement>();
    public permissionsExpanded = $state(true);
    public surfaceWidth = $state(0);
    public surfaceHeight = $state(0);

    public readonly page = $derived.by<PageState | null>(() => this.session.state.pages.get(this.pageId) ?? null);
    public readonly visible = $derived.by(
        () => this.available && !this.fullscreen.active && !!this.visibility.current?.isVisible,
    );
    public readonly automatic = $derived.by(() => !!this.visibility.current?.isAutomatic);
    public readonly captureControl = $derived.by(() => this.visibility.current?.captureControl ?? null);
    public readonly inspectorControls = $derived.by(() => this.visibility.current?.inspectorActions ?? []);
    public readonly commandSelection = $derived.by(() => this.state.selectingRegion && this.canCaptureRegion);
    public readonly validCustomSize = $derived.by(() => {
        const question = this.custom.answeredQuestion;
        return question &&
            question.width === this.width &&
            question.height === this.height &&
            question.available.width === this.availableSize.width &&
            question.available.height === this.availableSize.height
            ? (this.custom.current?.size ?? null)
            : null;
    });

    /** The embed's actual size, centered at one CSS pixel per point where the host can display it. */
    public readonly surfaceStyle = $derived.by(() => {
        const size = this.state.viewport;
        if (!size || PageFullscreen.includes(this.session.shell, this.pageId)) return undefined;
        const x = Math.max(0, Math.floor((this.surfaceWidth - size.width) / 2));
        const y = Math.max(0, Math.floor((this.surfaceHeight - size.height) / 2));
        return `width:${size.width}px;height:${size.height}px;left:${x}px;top:${y}px`;
    });

    public get offersImageClipboard(): boolean {
        return this.tools.offersImageClipboard;
    }

    public get canCaptureFullPage(): boolean {
        return this.visible && this.supports(EngineCapability.fullPageCapture);
    }

    public get canCaptureRegion(): boolean {
        return (
            this.available &&
            !this.fullscreen.active &&
            this.offersImageClipboard &&
            !!this.page?.live.url &&
            !this.page.live.failure &&
            !this.source.showsFailure &&
            this.supports(EngineCapability.viewportCapture)
        );
    }

    public get canInspect(): boolean {
        return (
            this.available &&
            !this.fullscreen.active &&
            this.supports(EngineCapability.inspector) &&
            !!this.page?.live.url
        );
    }

    /** A menu from this toolbar may only act while this page still presents it. */
    public get isCurrent(): boolean {
        return this.visible;
    }

    private readonly available = $derived.by(
        () =>
            this.source.active &&
            !!this.session.shell &&
            this.session.platform.supportsDeveloperToolbar &&
            this.page?.phase === PagePhase.live &&
            (this.page.tabId === null || this.page.windowId === this.session.windowId),
    );

    private get availableSize(): DeveloperViewportSize {
        return { width: this.surfaceWidth, height: this.surfaceHeight };
    }

    private readonly address = $derived(this.page?.live.address ?? "");
    private readonly toolbarQuestion = $derived(this.visibilityQuestion());

    // #endregion

    // #region Constructors

    public constructor(
        session: Session,
        pageId: string,
        source: DeveloperPageSource,
        commands: { forPage(pageId: string): CommandContext },
        menus: CoreMenuPresenter,
    ) {
        this.session = session;
        this.pageId = pageId;
        this.source = source;
        this.commands = commands;
        this.tools = DeveloperTools.of(session);
        this.fullscreen = new PageFullscreen(session.shell);
        this.state = this.tools.state(pageId);
        this.menus = new CoreMenuPresenter(session, this, menus.layer);
        this.visibility = new CoreAnswer(session, () => this.toolbarQuestion);
        this.custom = new CoreAnswer(session, () => this.customQuestion());
        $effect(() => this.followPage());
        $effect(() => this.followAddress());
        $effect(() => this.resetViewportIfTooLarge());
        $effect(() => {
            if (!this.canCaptureRegion) this.state.selectingRegion = false;
            if (this.fullscreen.active) {
                this.closeSiteSettings();
                this.closeViewportEditor();
            }
        });
    }

    // #endregion

    // #region Actions - Page

    public current(): CommandContext {
        return this.commands.forPage(this.pageId);
    }

    private followPage(): (() => void) | undefined {
        if (!this.available) return;
        const hide = this.tools.show(this);
        return () => {
            hide();
            this.state.selectingRegion = false;
        };
    }

    private followAddress(): void {
        this.url = this.address;
        this.state.selectingRegion = false;
    }

    public navigate(event: SubmitEvent): void {
        event.preventDefault();
        const input = this.url;
        if (!input.trim()) return;
        void this.session.core.send(Navigate({ pageId: this.pageId, input })).catch(() => undefined);
    }

    public copyLink(): void {
        this.menus.choose(MenuCommandChoice({ command: ShortcutCommand.copyPageLink }));
    }

    public inspect(action: SiteControlAction): void {
        this.menus.choose(DeveloperInspectorChoice({ action }));
    }

    private supports(capability: EngineCapability): boolean {
        const engines = this.session.state.engines?.engines;
        return engines?.find((engine) => engine.kind === this.page?.engine)?.capabilities.includes(capability) ?? false;
    }

    // #endregion

    // #region Actions - Toolbar

    public toggle(): void {
        if (this.state.override !== null) {
            this.setToolbarVisibility(!this.state.override);
            return;
        }
        const question = this.toolbarQuestion;
        if (!question) return;
        const answered = this.visibility.currentFor(question);
        if (answered) {
            this.setToolbarVisibility(!answered.isVisible);
            return;
        }
        void this.session.core.query(question).then(
            (answer) => {
                if (!this.available || this.fullscreen.active) return;
                const override = this.state.override;
                if (override !== null || this.toolbarQuestion === question)
                    this.setToolbarVisibility(!(override ?? answer.isVisible));
            },
            () => undefined,
        );
    }

    private setToolbarVisibility(visible: boolean): void {
        this.state.override = visible;
        if (visible) return;
        this.clearViewport();
        this.closeSiteSettings();
        this.closeViewportEditor();
    }

    private visibilityQuestion(): DeveloperToolbarVisibility | null {
        if (!this.available) return null;
        const address = URL.canParse(this.address) ? new URL(this.address) : null;
        const workspaces = this.session.state.workspaces;
        const persistent = [...workspaces.values()].find((workspace) => workspace.kind === WorkspaceKind.persistent);
        const preferences =
            persistent?.appPreferences ??
            workspaces.get(this.session.workspaceId)?.appPreferences ??
            AppPreferencesStatics.default;
        return DeveloperToolbarVisibility({
            automaticallyShows: preferences.automaticallyShowsDeveloperToolbar,
            override: this.state.override,
            hasViewport: this.state.viewport !== null,
            scheme: address?.protocol.slice(0, -1) ?? null,
            host: address?.hostname ?? null,
        });
    }

    public openTools(button: HTMLButtonElement): void {
        this.menus.openBelow(
            button,
            DeveloperToolsMenu({ context: this.current(), offersImageClipboard: this.offersImageClipboard }),
            0,
            this,
        );
    }

    public openSiteSettings(button: HTMLButtonElement): void {
        this.siteAnchor = this.siteAnchor ? undefined : button;
    }

    public closeSiteSettings(): void {
        this.siteAnchor = undefined;
    }

    // #endregion

    // #region Actions - Viewport

    public openViewport(button: HTMLButtonElement): void {
        this.viewportAnchor = button;
        this.menus.openBelow(
            button,
            DeveloperViewportMenu({
                pageId: this.pageId,
                selected: this.state.preset,
                available: this.availableSize,
            }),
            0,
            this,
        );
    }

    public selectViewport(preset: DeveloperViewportPreset): void {
        if (preset.editsSize) {
            const size = this.state.viewport ?? this.availableSize;
            this.width = String(size.width);
            this.height = String(size.height);
            this.editingViewport = true;
            return;
        }
        this.closeViewportEditor();
        if (preset.size) this.setViewport(preset, preset.size);
        else this.clearViewport();
    }

    public closeViewportEditor(): void {
        this.editingViewport = false;
    }

    public applyCustomViewport(event: SubmitEvent): void {
        event.preventDefault();
        const size = this.validCustomSize;
        if (size) this.setViewport(DeveloperViewportPreset.custom, size);
    }

    private customQuestion(): CustomDeveloperViewport | null {
        if (!this.editingViewport) return null;
        return CustomDeveloperViewport({ width: this.width, height: this.height, available: this.availableSize });
    }

    private setViewport(preset: DeveloperViewportPreset, size: DeveloperViewportSize): void {
        if (!this.fitsViewport(size)) return;
        this.state.preset = preset;
        this.state.viewport = size;
    }

    private fitsViewport(size: DeveloperViewportSize): boolean {
        return size.width <= this.surfaceWidth && size.height <= this.surfaceHeight;
    }

    private resetViewportIfTooLarge(): void {
        const size = this.state.viewport;
        if (!size || !this.available || this.fullscreen.active || !this.surfaceWidth || !this.surfaceHeight) return;
        if (this.fitsViewport(size)) return;
        // The desktop embed resizes the page when its presentation is scaled.
        this.clearViewport();
        this.state.selectingRegion = false;
        const normal = DeveloperViewportPreset.normal;
        WindowNotices.shared.post({ message: normal.title, symbol: normal.symbol });
    }

    private clearViewport(): void {
        this.state.viewport = null;
        this.state.preset = DeveloperViewportPreset.normal;
    }

    // #endregion

    // #region Actions - Capture

    public openCapture(button: HTMLButtonElement): void {
        this.menus.openBelow(
            button,
            DeveloperCaptureMenu({ context: this.current(), offersImageClipboard: this.offersImageClipboard }),
            0,
            this,
        );
    }

    public toggleCapture(): void {
        this.state.selectingRegion = this.canCaptureRegion && !this.state.selectingRegion;
    }

    public beginCapture(): void {
        if (this.canCaptureRegion) this.state.selectingRegion = true;
    }

    // #endregion
}
