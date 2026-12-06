import type { DownloadState } from "@crest/contracts";

import type { Downloads } from "../../Downloads.svelte";
import { DownloadCarrier } from "./DownloadCarrier";

// #region Types

/**
 * What the hand's moves do beyond the picture's own place, as the Mac's
 * `BrowserDownloadFilePickUp.Hand`: the button going down or coming up, the
 * file lifted, and the file put down, handed on or back in its place.
 */
export interface DownloadHand {
    press(isDown: boolean): void;
    lift(): void;
    put(isHandedOn: boolean): void;
}

interface DownloadPickUpSource {
    /** The download whose finished file the hand picks up, or null while it has none, which leaves a plain button. */
    readonly downloadId: string | null;
    /** The window's downloads, which carry the file out through the shell; none in development. */
    readonly downloads: Downloads | null;
    /** The file's picture where it lies now, which the hand lifts. */
    readonly picture: HTMLElement | null;
    /** What else the hand's moves do, if anything. */
    readonly hand: DownloadHand | null;
}

interface Press {
    readonly x: number;
    readonly y: number;
    readonly pointerId: number;
}

// #endregion

/**
 * A finished download's row, tile or file in the Library button's corner
 * laid open to the hand, as the Mac's `BrowserDownloadFilePickUp`: a click
 * opens the file, as the element's own click does, and a drag lifts the
 * file's very picture from exactly where it lies, under the pointer where
 * the press caught it, its place showing empty while it travels, and hands
 * the file itself on through the shell (`Downloads.dragFile`), copied
 * wherever it is put down. Put down where nothing takes it, the picture
 * slides back into its place and the place fills again (`DownloadCarrier`).
 *
 * The window never takes the file it carries itself: let go over it, the
 * file was not handed on and slides back. Where the shell carries no file,
 * as in development, the picture travels only within the window and comes
 * back when let go. A download without a finished file is not picked up at
 * all. Secondary clicks pass through to the element's menu.
 */
export class DownloadPickUp {
    // #region Static Variables

    /** How far the pointer moves with the button down before the file is lifted rather than clicked. */
    private static readonly liftDistance = 3;

    private static readonly primaryButton = 0;

    /** What the window hears of a file dragged over it, which it refuses while it carries the file itself. */
    private static readonly dragEvents = ["dragenter", "dragover", "drop"] as const;

    // #endregion

    // #region Variables

    private readonly source: DownloadPickUpSource;
    private press: Press | null = null;
    private following: AbortController | null = null;
    private carrier: DownloadCarrier | null = null;
    private gripX = 0;
    private gripY = 0;
    private pointerX = 0;
    private pointerY = 0;
    private carriesInWindow = false;
    private released = false;
    private swallowsClick = false;
    private carried = $state(false);

    /** Whether the file's picture travels with the pointer, so its own place shows empty. */
    public get isCarried(): boolean {
        return this.carried;
    }

    // #endregion

    // #region Constructors

    public constructor(source: DownloadPickUpSource) {
        this.source = source;
    }

    // #endregion

    // #region Actions - Files

    /** The download's identity while it has a finished file the hand can pick up, or null for a plain button. */
    public static finished(download: DownloadState): string | null {
        return download.phase.isComplete && download.destination ? download.id : null;
    }

    // #endregion

    // #region Actions - Hand

    /** Lays `element`, the row, tile or button the file is pressed on, open to the hand. */
    public attach(element: HTMLElement): () => void {
        const stop = new AbortController();
        element.addEventListener("pointerdown", (event) => this.down(event), { signal: stop.signal });
        // A file lifted and put back is not also opened by the press that lifted it.
        element.addEventListener("click", (event) => this.swallow(event), { capture: true, signal: stop.signal });
        return () => {
            stop.abort();
            if (this.carriesInWindow) this.letGo();
            else this.stopFollowing();
        };
    }

    private down(event: PointerEvent): void {
        if (event.button !== DownloadPickUp.primaryButton || event.ctrlKey) return;
        if (this.press || this.carrier || !this.source.downloadId) return;
        this.swallowsClick = false;
        this.press = { x: event.clientX, y: event.clientY, pointerId: event.pointerId };
        this.pointerX = event.clientX;
        this.pointerY = event.clientY;
        this.source.hand?.press(true);
        const following = new AbortController();
        this.following = following;
        addEventListener("pointermove", (moved) => this.move(moved), { signal: following.signal });
        addEventListener("pointerup", () => this.up(), { signal: following.signal });
        addEventListener("pointercancel", () => this.up(), { signal: following.signal });
    }

    private move(event: PointerEvent): void {
        const press = this.press;
        if (!press || event.pointerId !== press.pointerId) return;
        this.pointerX = event.clientX;
        this.pointerY = event.clientY;
        if (this.carriesInWindow) {
            this.carrier?.moveTo(event.clientX - this.gripX, event.clientY - this.gripY);
            return;
        }
        if (this.carrier) return;
        if (Math.hypot(event.clientX - press.x, event.clientY - press.y) < DownloadPickUp.liftDistance) return;
        void this.lift(press);
    }

    /** The button came up: a press not lifted is a click, which the element opens; a file carried in the window is let go. */
    private up(): void {
        if (this.carriesInWindow) {
            this.letGo();
            return;
        }
        if (this.carrier) {
            // The shell has yet to say whether it carries the file.
            this.released = true;
            return;
        }
        if (!this.press) return;
        this.press = null;
        this.stopFollowing();
        this.source.hand?.press(false);
    }

    /** Lifts the picture from where it lies and asks the shell to carry the file. */
    private async lift(press: Press): Promise<void> {
        const { downloadId, picture, downloads, hand } = this.source;
        hand?.press(false);
        if (!downloadId || !picture) {
            this.press = null;
            this.stopFollowing();
            return;
        }
        const origin = picture.getBoundingClientRect();
        this.gripX = press.x - origin.left;
        this.gripY = press.y - origin.top;
        this.swallowsClick = true;
        this.released = false;
        const carrier = DownloadCarrier.lift(picture, origin);
        this.carrier = carrier;
        this.carried = true;
        hand?.lift();
        const refusing = this.refuseDrops();
        const drop = await (
            downloads?.dragFile(downloadId, {
                x: origin.left,
                y: origin.top,
                width: origin.width,
                height: origin.height,
                pointerX: press.x,
                pointerY: press.y,
            }) ?? Promise.resolve(null)
        ).finally(() => refusing.abort());
        if (drop === null) {
            // The shell carries no file: the picture travels within the window, and comes back when let go.
            carrier.moveTo(this.pointerX - this.gripX, this.pointerY - this.gripY);
            if (this.released) this.letGo();
            else this.carriesInWindow = true;
            return;
        }
        this.press = null;
        this.stopFollowing();
        if (drop.handedOn) {
            carrier.remove();
            this.put(true);
            return;
        }
        carrier.moveTo(drop.x - this.gripX, drop.y - this.gripY);
        carrier.slideBack(() => this.put(false));
    }

    /** The file carried in the window was let go where nothing takes it, so it slides back. */
    private letGo(): void {
        this.carriesInWindow = false;
        this.press = null;
        this.stopFollowing();
        const carrier = this.carrier;
        if (carrier) carrier.slideBack(() => this.put(false));
        else this.put(false);
    }

    private put(isHandedOn: boolean): void {
        this.carrier = null;
        this.carried = false;
        this.source.hand?.put(isHandedOn);
    }

    private stopFollowing(): void {
        this.following?.abort();
        this.following = null;
    }

    /**
     * Refuses the file to the window while the shell carries it, until the
     * returned controller aborts, so the window neither takes it nor opens
     * it in its own place.
     */
    private refuseDrops(): AbortController {
        const refusing = new AbortController();
        for (const type of DownloadPickUp.dragEvents) {
            addEventListener(type, (event) => this.refuse(event), { capture: true, signal: refusing.signal });
        }
        return refusing;
    }

    private refuse(event: DragEvent): void {
        event.preventDefault();
        event.stopPropagation();
        if (event.dataTransfer) event.dataTransfer.dropEffect = "none";
    }

    private swallow(event: MouseEvent): void {
        if (!this.swallowsClick) return;
        this.swallowsClick = false;
        event.preventDefault();
        event.stopImmediatePropagation();
    }

    // #endregion
}
