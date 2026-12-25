import { motion as tokens } from "@crest/design";

import type { Timing } from "../../animation/MotionTypes";
import { Timed } from "../../animation/Timed";

/**
 * The picture of a file the hand carries, as the Mac's
 * `BrowserDownloadFilePickUpView` lifts it: a copy of the picture as it
 * shows, laid over the window exactly where it lay. It travels with the
 * pointer while the window itself carries the file, and slides back, whole,
 * from where it was let go to where it was lifted from, handing the file
 * back to its place as it lands, so the file never vanishes on the way.
 */
export class DownloadCarrier {
    // #region Static Variables

    /** How far through its slide back the picture hands the file back to its place: within a point of it, where the slide only eases in. */
    private static readonly handBackShare = 0.8;

    /** How long the picture stays over the file put back, in milliseconds, so the file shows in its place before the picture goes. */
    private static readonly handBackOverlap = 33;

    /** The slide back: the Mac's curve, over the fan reveal's length. */
    private static readonly slide: Timing = {
        duration: tokens.utilityFanReveal.visualDuration,
        ease: [0.2, 0.9, 0.3, 1],
    };

    // #endregion

    // #region Variables

    private readonly frame: HTMLElement;
    private readonly origin: DOMRectReadOnly;
    private x = 0;
    private y = 0;

    // #endregion

    // #region Constructors

    private constructor(frame: HTMLElement, origin: DOMRectReadOnly) {
        this.frame = frame;
        this.origin = origin;
    }

    // #endregion

    // #region Actions - Carrying

    /**
     * Lays a copy of `picture` over the window at `origin`, where it shows
     * now, drawn at that size, unseen until it travels or comes back.
     */
    public static lift(picture: HTMLElement, origin: DOMRectReadOnly): DownloadCarrier {
        const frame = document.createElement("div");
        frame.className = "download-carrier";
        frame.style.left = `${origin.left}px`;
        frame.style.top = `${origin.top}px`;
        frame.style.width = `${origin.width}px`;
        frame.style.height = `${origin.height}px`;
        frame.style.visibility = "hidden";
        const copy = picture.cloneNode(true) as HTMLElement;
        const { offsetWidth, offsetHeight } = picture;
        // As it shows, wherever it lay and however it was turned or scaled there.
        copy.style.position = "absolute";
        copy.style.left = "0";
        copy.style.top = "0";
        copy.style.margin = "0";
        copy.style.opacity = "1";
        copy.style.transition = "none";
        copy.style.animation = "none";
        copy.style.width = `${offsetWidth}px`;
        copy.style.height = `${offsetHeight}px`;
        copy.style.transformOrigin = "0 0";
        copy.style.transform = `scale(${offsetWidth > 0 ? origin.width / offsetWidth : 1})`;
        // In the ink it showed in where it lay, which the window's top doesn't give it.
        const originals = [picture, ...picture.querySelectorAll<HTMLElement>("*")];
        const copies = [copy, ...copy.querySelectorAll<HTMLElement>("*")];
        originals.forEach((original, index) => {
            copies[index]?.style.setProperty("color", getComputedStyle(original).color);
        });
        frame.append(copy);
        document.body.append(frame);
        return new DownloadCarrier(frame, origin);
    }

    /** Shows the picture with its top left at `x`, `y` in the window. */
    public moveTo(x: number, y: number): void {
        this.x = x - this.origin.left;
        this.y = y - this.origin.top;
        this.frame.style.visibility = "visible";
        this.frame.style.transform = `translate(${this.x}px, ${this.y}px)`;
    }

    /**
     * Slides the picture back from where it shows to where it was lifted
     * from; `handBack` puts the file back in its place as the picture lands,
     * a moment before the picture goes.
     */
    public slideBack(handBack: () => void): void {
        const { duration, css } = Timed.of(DownloadCarrier.slide);
        const length = Timed.reducesMotion() ? 0 : duration;
        this.frame.style.visibility = "visible";
        this.frame.style.transform = "";
        this.frame.animate(
            [{ transform: `translate(${this.x}px, ${this.y}px)` }, { transform: "translate(0px, 0px)" }],
            { duration: length, easing: css, fill: "forwards" },
        );
        window.setTimeout(() => {
            handBack();
            window.setTimeout(() => this.remove(), DownloadCarrier.handBackOverlap);
        }, length * DownloadCarrier.handBackShare);
    }

    /** Takes the picture away, as the file was handed on. */
    public remove(): void {
        this.frame.remove();
    }

    // #endregion
}
