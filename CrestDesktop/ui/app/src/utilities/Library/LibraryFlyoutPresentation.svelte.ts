import { DesignMotion } from "@crest/contracts";

/**
 * Whether the Library button's list of recent downloads shows above it, and
 * what the hand is doing with the files in its corner, as the Mac's
 * `BrowserSidebarLibraryFlyoutPresentation`.
 *
 * The list shows once the pointer has rested on the button as long as it
 * rests on a tab before the tab's preview shows, and goes a moment after the
 * pointer leaves both the button and the list, so the pointer can move from
 * one to the other. Opening the Library or a file, or handing a file on,
 * hides it at once; it stays while a file is carried out of it.
 */
export class LibraryFlyoutPresentation {
    // #region Variables

    private shown = $state(false);
    private onButton = $state(false);
    private pressed = $state.raw<string | null>(null);
    private carried = $state.raw<string | null>(null);
    private onList = false;
    private carrying = false;
    private pending: number | undefined;

    /** Whether the list shows. */
    public get isShown(): boolean {
        return this.shown;
    }

    /** Whether the pointer rests on the button. */
    public get isOnButton(): boolean {
        return this.onButton;
    }

    /** The file under the pressed button. */
    public get pressedId(): string | null {
        return this.pressed;
    }

    /**
     * The file last picked up from the corner, whose picture travels with the
     * pointer, so its own place shows empty until it is put back. A file
     * handed on keeps its place empty as it leaves.
     */
    public get carriedId(): string | null {
        return this.carried;
    }

    // #endregion

    // #region Mutators

    /** The pointer came onto the button or left it. The list shows only where it has something to list. */
    public pointerOnButton(isOn: boolean, hasDownloads: boolean): void {
        this.onButton = isOn;
        if (isOn && hasDownloads && !this.shown && this.pressed === null && !this.carrying) {
            this.wait(DesignMotion.previewRestMilliseconds, () => this.show());
        } else {
            this.settle();
        }
    }

    /** The pointer came onto the list or left it. */
    public pointerOnList(isOn: boolean): void {
        this.onList = isOn;
        this.settle();
    }

    /** The button went down on a file or came up. A press holds the list back rather than opening it under the hand. */
    public press(fileId: string, isDown: boolean): void {
        if (!isDown) {
            if (this.pressed === fileId) this.pressed = null;
            return;
        }
        this.pressed = fileId;
        if (!this.shown) this.cancelPending();
    }

    /** The file was picked up and travels with the pointer. */
    public lift(fileId: string): void {
        this.pressed = null;
        this.carrying = true;
        this.carried = fileId;
        if (!this.shown) this.cancelPending();
    }

    /** The carried file was put down: handed on, which hides the list, or back in its place, which shows it again. */
    public put(fileId: string, isHandedOn: boolean): void {
        this.carrying = false;
        if (isHandedOn) {
            this.dismiss();
        } else {
            if (this.carried === fileId) this.carried = null;
            this.settle();
        }
    }

    /** Hides the list at once, as the person acts on it. */
    public dismiss(): void {
        this.cancelPending();
        this.shown = false;
    }

    private show(): void {
        this.shown = true;
        if (!this.carrying) this.carried = null;
    }

    /**
     * Keeps the list while the pointer is on the button or the list, or a
     * file is carried out of it, and hides it a moment after the pointer
     * leaves both.
     */
    private settle(): void {
        if (this.onButton || this.onList || this.carrying) {
            if (this.shown) this.cancelPending();
            return;
        }
        if (!this.shown) {
            this.cancelPending();
            return;
        }
        this.wait(DesignMotion.previewLeaveMilliseconds, () => {
            this.shown = false;
        });
    }

    private cancelPending(): void {
        clearTimeout(this.pending);
        this.pending = undefined;
    }

    private wait(milliseconds: number, change: () => void): void {
        clearTimeout(this.pending);
        this.pending = window.setTimeout(() => {
            this.pending = undefined;
            change();
        }, milliseconds);
    }

    // #endregion
}
