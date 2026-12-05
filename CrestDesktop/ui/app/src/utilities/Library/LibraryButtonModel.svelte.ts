import { Tween } from "svelte/motion";

import { type BrandColor, DesignLayout, type SpaceTextTone, UtilitySurface } from "@crest/contracts";
import { entranceScale, motion as tokens } from "@crest/design";

import { PoseAnimation } from "../../animation/PoseAnimation";
import { Timed } from "../../animation/Timed";
import { BrandColorStyle } from "../../appearance/BrandColorStyle";
import { KeyboardKey } from "../../core/KeyboardKey";
import type { CoreMenuPresenter } from "../../shell/ContextMenu/CoreMenuPresenter";
import type { UtilityPresentation } from "../UtilityPresentation.svelte";

/**
 * The Library button at the end of the sidebar's top strip, matching the
 * Mac's `BrowserSidebarLibraryButton`: it opens the shown Space's Library in
 * the sidebar or closes it, its symbol filled while it is open; a ring around
 * it shows running downloads' progress, a badge counts finished downloads
 * nobody has looked at, and it bounces as a download lands in it. Its menu,
 * which the core answers (`LibraryMenu`), opens one of the Library's lists on
 * its own.
 */
export class LibraryButtonModel {
    // #region Static Variables

    private static readonly mousePointerType = "mouse";
    private static readonly pressedScale = 0.9;
    private static readonly restingScale = 1;
    private static readonly openStrokeWidth = 2.25;
    private static readonly closedStrokeWidth = 1.75;

    // #endregion

    // #region Variables

    private readonly presentation: UtilityPresentation;
    private readonly menus: CoreMenuPresenter;
    private readonly pressed: Tween<number>;

    /** The button's name and help, the Library's own. */
    public readonly label = UtilitySurface.library.title;

    public readonly symbol = UtilitySurface.library.symbol;

    public get isOpen(): boolean {
        return this.presentation.isOpen;
    }

    /** How many downloads finished unseen, while there are any, which the button's accessible value adds. */
    public get ariaDescription(): string | undefined {
        return this.presentation.badge?.unseenAccessibilityValue || undefined;
    }

    /** Whether a download is moving bytes, which rings the button. */
    public get showsProgress(): boolean {
        return this.presentation.badge?.isTransferring ?? false;
    }

    public get progress(): number | null {
        return this.presentation.badge?.progress ?? null;
    }

    public get progressInk(): string {
        return BrandColorStyle.css(this.badgeColor);
    }

    /** The ring's diameter; it draws at the ring's own two-point width, as the Mac's. */
    public readonly progressDiameter = DesignLayout.sidebarPointerTarget;

    /** The symbol's stroke, heavier while the Library is open, where the Mac fills it. */
    public get symbolStrokeWidth(): number {
        return this.presentation.isOpen ? LibraryButtonModel.openStrokeWidth : LibraryButtonModel.closedStrokeWidth;
    }

    public get transformStyle(): string | undefined {
        return this.pressed.current === LibraryButtonModel.restingScale ? undefined : `scale(${this.pressed.current})`;
    }

    public get showsBadge(): boolean {
        return (this.presentation.badge?.newCount ?? 0) > 0;
    }

    public get badgeCount(): number {
        return this.presentation.badge?.displayedCount ?? 0;
    }

    public get badgeUsesDangerTint(): boolean {
        return this.presentation.badge?.usesDangerTint ?? false;
    }

    public get badgeColor(): BrandColor {
        return this.presentation.badgeColor;
    }

    public get badgeTone(): SpaceTextTone {
        return this.presentation.badgeTone;
    }

    // #endregion

    // #region Constructors

    public constructor(presentation: UtilityPresentation, menus: CoreMenuPresenter) {
        this.presentation = presentation;
        this.menus = menus;
        const press = Timed.of(tokens.press);
        this.pressed = new Tween(LibraryButtonModel.restingScale, { duration: press.duration, easing: press.easing });
    }

    // #endregion

    // #region Actions - Input

    /** Opens the Library, or closes it. */
    public toggle(): void {
        this.presentation.toggleLibrary();
    }

    public handlePointerDown(event: PointerEvent): void {
        const primary =
            event.pointerType === LibraryButtonModel.mousePointerType ? event.button <= 0 : event.isPrimary !== false;
        if (!primary) return;
        this.pressed.target = LibraryButtonModel.pressedScale;
        const release = (): void => {
            this.pressed.target = LibraryButtonModel.restingScale;
            removeEventListener("pointerup", release);
            removeEventListener("pointercancel", release);
        };
        addEventListener("pointerup", release);
        addEventListener("pointercancel", release);
    }

    public handleKeyDown(event: KeyboardEvent): void {
        if (KeyboardKey.enter.matches(event) && !event.repeat) this.pressed.target = LibraryButtonModel.pressedScale;
    }

    public handleKeyUp(event: KeyboardEvent): void {
        if (KeyboardKey.enter.matches(event)) this.pressed.target = LibraryButtonModel.restingScale;
    }

    public handleBlur(): void {
        this.pressed.target = LibraryButtonModel.restingScale;
    }

    /** Offers the Library's lists, from the core (`LibraryMenu`), in place of the system's menu. */
    public handleContextMenu(event: MouseEvent): void {
        event.preventDefault();
        const question = this.presentation.libraryMenu();
        if (question) this.menus.openAt(event, question);
    }

    /** Keeps the button as the one a finished download flies to while it is on screen. */
    public attachTrigger(button: HTMLButtonElement): () => void {
        return this.presentation.attachTrigger(button);
    }

    /** Approximates the Mac's symbol bounce when a download reaches the button. */
    public attachBounce(node: HTMLElement): void {
        let last: number | undefined;
        $effect(() => {
            const count = this.presentation.downloadArrival;
            const changed = last !== undefined && count !== last;
            last = count;
            if (!changed || Timed.reducesMotion()) return;
            const animation = PoseAnimation.play(node, { scale: entranceScale }, { scale: 1 }, tokens.contentState);
            return () => animation.cancel();
        });
    }

    // #endregion
}
