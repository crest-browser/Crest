import { BrowserCommand, type PageState, SidebarChromeLabel } from "@crest/contracts";

import type { Browsing } from "../core/Browsing";
import type { CoreMenuPresenter, MenuChoiceScope, MenuQuestion } from "./ContextMenu/CoreMenuPresenter";
import type { NavigationHistoryControl } from "./NavigationHistoryControl";

// #region Types

/** What the window lends its navigation buttons, read as it stands now. */
export interface NavigationButtonsSource {
    readonly browsing: Browsing;
    readonly menus: CoreMenuPresenter;
    readonly windowId: string;
    readonly page: PageState | null;
}

/** A navigation button with a secondary menu, as in BrowserNavigationMenuModifier. */
export interface NavigationMenuControl {
    isAvailable(page: PageState): boolean;
    isCurrent?(source: NavigationButtonsSource, page: PageState): boolean;
    question(source: NavigationButtonsSource, page: PageState): MenuQuestion;
}

// #endregion

/** Back, Forward, and Reload or Stop for the page the window shows. */
export class NavigationButtonsModel {
    // #region Static Variables

    /** How long a press rests on a navigation button before its menu opens. */
    private static readonly holdDelay = 400;

    /** How far the pointer may wander before a held press stops counting. */
    private static readonly holdTolerance = 6;

    // #endregion

    // #region Variables

    private readonly source: NavigationButtonsSource;
    public readonly toolbarLabel = SidebarChromeLabel.navigation.text;
    private holdTimer: ReturnType<typeof setTimeout> | null = null;
    private holdOrigin: { readonly x: number; readonly y: number } | null = null;

    /** The control whose held press opened its menu, so the click that ends the press does not also activate it. */
    private heldOpen: NavigationMenuControl | null = null;

    /** Whether the page is loading, so the third button stops it. */
    public get isLoading(): boolean {
        return this.source.page?.live.isLoading ?? false;
    }

    /** Whether there is a page to reload or stop. */
    public get hasPage(): boolean {
        return this.source.page !== null;
    }

    public get reloadLabel(): string {
        return this.isLoading ? "Stop" : "Reload";
    }

    /** The command the third button does the same as. */
    public get reloadCommand(): BrowserCommand {
        return this.isLoading ? BrowserCommand.stopLoading : BrowserCommand.reloadPage;
    }

    // #endregion

    // #region Constructors

    /** Follows `source`, dropping a press still being held when the buttons go away. */
    public constructor(source: NavigationButtonsSource) {
        this.source = source;
        $effect(() => {
            void this.source.page?.id;
            return () => this.releaseHold();
        });
    }

    // #endregion

    // #region Actions - Navigation

    /** Whether `control` can step the page now. */
    public isAvailable(control: NavigationHistoryControl): boolean {
        return control.isAvailable(this.source.page);
    }

    /** Steps the page in `control`'s direction. */
    public navigate(control: NavigationHistoryControl): void {
        const page = this.source.page;
        if (!page) return;
        control.navigate(this.source.browsing, page);
    }

    /** Stops the page loading, or loads it again. */
    public reloadOrStop(): void {
        const page = this.source.page;
        if (!page) return;
        void (page.live.isLoading ? this.source.browsing.stop(page.id) : this.source.browsing.reload(page.id));
    }

    // #endregion

    // #region Actions - Navigation Menus

    /** Suppresses only the pointer click that finishes a held press. */
    public captureClick(control: NavigationMenuControl, event: MouseEvent): void {
        if (event.detail > 0 && this.heldOpen === control) event.stopPropagation();
        this.heldOpen = null;
    }

    /** Opens the menu at the pointer even when the button currently shows Stop. */
    public openMenu(control: NavigationMenuControl, event: MouseEvent & { currentTarget: HTMLElement }): void {
        this.releaseHold();
        const page = this.source.page;
        if (!page) return;
        this.source.menus.openAt(
            event,
            control.question(this.source, page),
            this.scope(control, event.currentTarget, page),
        );
    }

    /** Starts timing a primary press on the button. */
    public press(control: NavigationMenuControl, event: PointerEvent & { currentTarget: HTMLElement }): void {
        this.heldOpen = null;
        const page = this.source.page;
        if (!event.isPrimary || event.button !== 0 || !page || !control.isAvailable(page)) return;
        this.releaseHold();
        const anchor = event.currentTarget;
        this.holdOrigin = { x: event.clientX, y: event.clientY };
        this.holdTimer = setTimeout(() => this.holdElapsed(control, anchor, page.id), NavigationButtonsModel.holdDelay);
    }

    /** Lets a held press go when the pointer wanders off its start. */
    public pointerMoved(event: PointerEvent): void {
        const origin = this.holdOrigin;
        if (!origin) return;
        if (Math.hypot(event.clientX - origin.x, event.clientY - origin.y) > NavigationButtonsModel.holdTolerance)
            this.releaseHold();
    }

    /** Ends a press before it was held long enough. */
    public releaseHold(): void {
        if (this.holdTimer !== null) clearTimeout(this.holdTimer);
        this.holdTimer = null;
        this.holdOrigin = null;
    }

    private holdElapsed(control: NavigationMenuControl, anchor: HTMLElement, pageId: string): void {
        this.releaseHold();
        const page = this.source.page;
        if (!page || page.id !== pageId || !anchor.isConnected || !control.isAvailable(page)) return;
        this.heldOpen = control;
        this.source.menus.openBelow(anchor, control.question(this.source, page), 4, this.scope(control, anchor, page));
    }

    /** A menu choice stays with the button and page that opened it. */
    private scope(control: NavigationMenuControl, anchor: HTMLElement, page: PageState): MenuChoiceScope {
        const source = this.source;
        return {
            get isCurrent() {
                if (!anchor.isConnected || source.page?.id !== page.id) return false;
                return control.isCurrent?.(source, page) ?? true;
            },
        };
    }

    // #endregion
}
