import { WindowChromeLabel } from "@crest/contracts";

/**
 * What a launch shows while its library opens, as the Mac's
 * `BrowserApplicationLaunch` and `BrowserLibraryPreparationView` do: a
 * spinner once the core has taken a moment, as a large library does at every
 * launch, and the words only when it takes as long as it does when an update
 * moves the library into new files. The core opens the
 * library on the browser process's main thread, which shows nothing new of
 * its own meanwhile, so the window's first frame is on screen before that
 * starts, and the spinner and the words are drawn into it.
 */
export class LibraryPreparation {
    // #region Static Variables

    /** How long the library opens, in milliseconds, before the window shows the spinner. */
    private static readonly patience = 1000;

    /** How long it opens, in milliseconds, before the window says why. */
    private static readonly longPatience = 4000;

    /** The longest the library waits, in milliseconds, for the window's first frame. */
    private static readonly frameLimit = 100;

    // #endregion

    // #region Variables

    /** Whether the spinner shows. It stays until the window has something else to show. */
    public shown: boolean;

    /** Whether the words show below it. */
    public saysWhy: boolean;

    public readonly title = WindowChromeLabel.preparingLibrary.text;

    // #endregion

    // #region Constructors

    public constructor() {
        this.shown = $state(false);
        this.saysWhy = $state(false);
    }

    // #endregion

    // #region Actions - Waiting

    /** Answers what `open` opens, showing the spinner, then the words, if it takes longer than a moment. */
    public async during<T>(open: () => Promise<T>): Promise<T> {
        await this.firstFrame();
        const wait = setTimeout(() => (this.shown = true), LibraryPreparation.patience);
        const longWait = setTimeout(() => (this.saysWhy = true), LibraryPreparation.longPatience);
        try {
            return await open();
        } finally {
            clearTimeout(wait);
            clearTimeout(longWait);
        }
    }

    /** Waits until the window's first frame is drawn: the frame after it begins then. A hidden window draws none. */
    private firstFrame(): Promise<void> {
        if (document.hidden) return Promise.resolve();
        return new Promise((resolve) => {
            setTimeout(resolve, LibraryPreparation.frameLimit);
            requestAnimationFrame(() => requestAnimationFrame(() => resolve()));
        });
    }

    // #endregion
}
