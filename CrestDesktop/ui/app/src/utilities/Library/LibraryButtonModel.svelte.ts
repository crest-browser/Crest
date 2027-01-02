import { Tween } from "svelte/motion";

import { MenuCommandChoice, UtilitySurface } from "@crest/contracts";
import { entranceScale, motion as tokens } from "@crest/design";

import { PoseAnimation } from "../../animation/PoseAnimation";
import { Timed } from "../../animation/Timed";
import { KeyboardKey } from "../../core/KeyboardKey";
import type { CoreMenuPresenter } from "../../shell/ContextMenu/CoreMenuPresenter";
import type { UtilityPresentation } from "../UtilityPresentation.svelte";
import { DownloadPickUp } from "./DownloadPickUp.svelte";
import type { LibraryCornerState } from "./LibraryCornerState.svelte";
import { LibraryText } from "./LibraryText";

/**
 * The Library button at the end of the sidebar's top strip, matching the
 * Mac's `BrowserSidebarLibraryButton`: it opens the shown Space's Library in
 * the sidebar or closes it, its symbol filled while it is open, and it
 * bounces as a download lands in it. Finished files nobody has looked at
 * pile up in place of its symbol (`LibraryCornerState`), and the button then
 * opens the top one. Resting the pointer on it lists the newest downloads up
 * from it. Its menu, which the core answers (`LibraryMenu`), opens one of the
 * Library's lists on its own.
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
    private readonly corner: LibraryCornerState;
    private readonly pressed: Tween<number>;
    private readonly pickUp: DownloadPickUp;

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

    /** The symbol's stroke, heavier while the Library is open, where the Mac fills it. */
    public get symbolStrokeWidth(): number {
        return this.presentation.isOpen ? LibraryButtonModel.openStrokeWidth : LibraryButtonModel.closedStrokeWidth;
    }

    public get transformStyle(): string | undefined {
        return this.pressed.current === LibraryButtonModel.restingScale ? undefined : `scale(${this.pressed.current})`;
    }

    /** Whether the Library's symbol shows, where no new files pile up in its place. */
    public get showsSymbol(): boolean {
        return this.corner.top === null;
    }

    /** The button's name: the Library's, or opening the file on top of its pile. */
    public get ariaLabel(): string {
        const top = this.corner.top;
        return top ? LibraryText.openFile(top.filename) : this.label;
    }

    /** The button's help: the Library's name, or the name of the file on top of its pile. */
    public get help(): string {
        return this.corner.top?.filename ?? this.label;
    }

    /** Whether the button says it opens the Library, which it doesn't while it opens a file. */
    public get ariaExpanded(): boolean | undefined {
        return this.corner.top ? undefined : this.isOpen;
    }

    // #endregion

    // #region Constructors

    public constructor(presentation: UtilityPresentation, menus: CoreMenuPresenter, corner: LibraryCornerState) {
        this.presentation = presentation;
        this.menus = menus;
        this.corner = corner;
        // The pile's top file, which the button opens, or picks up and hands on.
        this.pickUp = new DownloadPickUp({
            get downloadId() {
                return corner.top?.id ?? null;
            },
            get downloads() {
                return corner.downloads;
            },
            get picture() {
                const top = corner.top;
                return top && corner.picture(top.id);
            },
            get hand() {
                const top = corner.top;
                return top && corner.hand(top.id);
            },
        });
        const press = Timed.of(tokens.press);
        this.pressed = new Tween(LibraryButtonModel.restingScale, { duration: press.duration, easing: press.easing });
    }

    // #endregion

    // #region Actions - Input

    /** Opens the file on top of the pile, or else opens the Library or closes it. */
    public activate(): void {
        if (this.corner.top) this.corner.openTop();
        else this.menus.choose(MenuCommandChoice({ command: UtilitySurface.library.command }));
    }

    /** The pointer came onto the button or left it, which lists the newest downloads up from it once it rests. */
    public pointerOn(isOn: boolean): void {
        this.corner.flyout.pointerOnButton(isOn, this.corner.listsDownloads);
    }

    /**
     * The button goes down: the Library's symbol gives under it. On a pile,
     * the hand takes the press instead (`DownloadPickUp`): the top file
     * settles, and holds the list back.
     */
    public handlePointerDown(event: PointerEvent): void {
        const primary =
            event.pointerType === LibraryButtonModel.mousePointerType ? event.button <= 0 : event.isPrimary !== false;
        if (!primary || this.corner.top) return;
        this.pressed.target = LibraryButtonModel.pressedScale;
        const release = (): void => {
            this.pressed.target = LibraryButtonModel.restingScale;
            removeEventListener("pointerup", release);
            removeEventListener("pointercancel", release);
        };
        addEventListener("pointerup", release);
        addEventListener("pointercancel", release);
    }

    /**
     * Enter presses the button in. Escape closes the open Library: a click
     * leaves the keyboard on the button, which a Mac button never takes, so
     * Escape lands here rather than in the Library.
     */
    public handleKeyDown(event: KeyboardEvent): void {
        if (KeyboardKey.escape.matches(event) && !event.isComposing && this.isOpen && !this.menus.showsMenu) {
            event.preventDefault();
            event.stopPropagation();
            this.presentation.dismiss();
            return;
        }
        if (KeyboardKey.enter.matches(event) && !event.repeat && !this.corner.top)
            this.pressed.target = LibraryButtonModel.pressedScale;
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

    /** Lays the button open to the hand, which opens the pile's top file or picks it up. */
    public attachPickUp(button: HTMLButtonElement): () => void {
        return this.pickUp.attach(button);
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
