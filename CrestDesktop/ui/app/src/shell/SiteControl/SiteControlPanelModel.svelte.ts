import {
    type PageState,
    type SiteControls,
    type SiteControlsContent,
    type SiteControlsPermissionMenu,
    type SpaceState,
} from "@crest/contracts";

import { CoreAnswer } from "../../core/CoreAnswer.svelte";
import type { Session } from "../../Session";
import type { PagePopupNotice } from "../BlockedPopups";
import type { CoreMenuPresenter } from "../ContextMenu/CoreMenuPresenter";
import type { WaitingPermission } from "../prompts/WaitingPermission";
import type { ReaderModeControl } from "../ReaderMode/ReaderModeControl";
import { AcceptedSiteAction } from "./AcceptedSiteAction";
import { SiteControlPanelActions } from "./SiteControlPanelActions";
import type { SiteControlsPopover } from "./SiteControlsPopover.svelte";

// #region Types

/** The window and the site its address field is presenting. */
export interface SiteControlPanelSource {
    readonly session: Session;
    readonly menus: CoreMenuPresenter;
    readonly space: SpaceState;
    readonly page: PageState;
    readonly reader: ReaderModeControl | null;
    readonly notice: PagePopupNotice | null;
    readonly popover: SiteControlsPopover;
}

// #endregion

import { SurfaceFocus } from "../SurfaceFocus";

/** Presents the prepared document's controls, aligned and focused under the address field. */
export class SiteControlPanelModel {
    // #region Static Variables

    /** The space left between a flyout and the viewport edge. */
    private static readonly edgeInset = 4;

    // #endregion

    // #region Variables

    /** The live inputs for this presentation. */
    private readonly source: SiteControlPanelSource;

    /** The prepared answer and its subsequent core refreshes. */
    private readonly answer: CoreAnswer<SiteControls>;

    /** The actions performed when someone uses the prepared controls. */
    public readonly actions: SiteControlPanelActions;

    /** The panel used to align its arrow and receive focus. */
    public element = $state<HTMLDivElement>();

    /** The arrow's horizontal offset from the panel's leading edge. */
    public arrowOffset = $state<string>();

    /** The panel's left edge in its address area's coordinates. */
    public leftOffset = $state<string>();

    /** The panel's top edge in viewport pixels, measured without its entrance transform. */
    public topOffset = $state<string>();

    /** Whether the permission rows are disclosed. */
    public permissionsExpanded = $state(true);

    /** The prepared content, while it still describes the published document. */
    public readonly content = $derived.by<SiteControlsContent | null>(() => {
        if (this.answer.refusal) return null;
        const content = this.answer.current;
        return content && this.source.popover.canShow(content) ? content : null;
    });

    /** The most urgent waiting item appears just under the header, as in SiteControlsWaitingItem. */
    public readonly waiting = $derived.by<WaitingPermission | null>(() => this.source.popover.waiting);

    /** A page's blocked-pop-up notice is shown when no request is waiting. */
    public readonly shownNotice = $derived.by<PagePopupNotice | null>(() => (this.waiting ? null : this.source.notice));

    /** Whether the shell offers the prepared extension actions. */
    public get showsExtensions(): boolean {
        return Boolean(this.source.session.shell && this.content?.showsExtensions);
    }

    /** Whether the panel has a connection or an error to describe. */
    public get showsConnection(): boolean {
        return Boolean(this.content?.connection.originName || this.source.page.siteControlDocument?.isErrorPage);
    }

    // #endregion

    // #region Constructors

    /** Holds the popover's first answer and binds the panel's DOM effects to its lifetime. */
    public constructor(source: SiteControlPanelSource) {
        this.source = source;
        const { session, popover } = source;
        this.answer = new CoreAnswer(session, () => popover.question(), popover.prepared);
        this.actions = new SiteControlPanelActions(session, popover);
        $effect(() => this.align());
        $effect(() => this.listen());
    }

    // #endregion

    // #region Actions - Presentation

    /** Opens or closes the site's permission rows. */
    public togglePermissions(): void {
        this.permissionsExpanded = !this.permissionsExpanded;
    }

    /** Opens the prepared row's menu for as long as that document can receive the choice. */
    public openPermissionMenu(anchor: HTMLElement, menu: SiteControlsPermissionMenu): void {
        const scope = new AcceptedSiteAction(this.source.session.core, menu.target);
        this.source.menus.openBelow(anchor, menu, 0, scope);
    }

    /** Positions the flyout while its address area is mounted and sized. */
    private align(): (() => void) | undefined {
        const element = this.element;
        const area = element?.offsetParent;
        const trigger = area?.querySelector(".site-control-trigger");
        if (!element || !area || !trigger) return;
        const place = (): void => this.place(element, area, trigger);
        place();
        const observer = new ResizeObserver(place);
        observer.observe(area);
        window.addEventListener("resize", place);
        return () => {
            observer.disconnect();
            window.removeEventListener("resize", place);
        };
    }

    /** Clamps the panel to both edges while keeping its arrow over the trigger. */
    private place(element: HTMLElement, area: Element, trigger: Element): void {
        const bounds = trigger.getBoundingClientRect();
        const anchor = area.getBoundingClientRect();
        const center = bounds.left + bounds.width / 2;
        const width = element.offsetWidth;
        const inset = SiteControlPanelModel.edgeInset;
        const preferred = Math.max(anchor.left - inset, center - width / 2);
        const left = Math.max(inset, Math.min(preferred, document.documentElement.clientWidth - inset - width));
        this.leftOffset = `${left - anchor.left}px`;
        this.arrowOffset = `${center - left}px`;
        this.topOffset = `${anchor.top + element.offsetTop}px`;
    }

    /** Routes outside presses and Escape to the popover while it is mounted. */
    private listen(): () => void {
        const { popover, menus } = this.source;
        const away = (event: PointerEvent): void => popover.clickAway(event, menus.showsMenu);
        const escape = (event: KeyboardEvent): void => {
            const panel = this.element;
            if (panel && SurfaceFocus.isFront(panel)) popover.keyDown(event, menus.showsMenu);
        };
        window.addEventListener("pointerdown", away, true);
        window.addEventListener("keydown", escape);
        return () => {
            window.removeEventListener("pointerdown", away, true);
            window.removeEventListener("keydown", escape);
        };
    }

    // #endregion
}
