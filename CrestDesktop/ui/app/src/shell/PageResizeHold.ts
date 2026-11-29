/** Holds embedded pages in live resizing until all of the window's gestures release them. */
export class PageResizeHold {
    // #region Static Variables

    private static count = 0;

    // #endregion

    // #region Actions - Resizing

    /** Marks the page surfaces so their contents can update after their frame changes. */
    public static take(): () => void {
        if (PageResizeHold.count++ === 0) PageResizeHold.mark(true);
        let held = true;
        return () => {
            if (!held) return;
            held = false;
            if (--PageResizeHold.count === 0) PageResizeHold.mark(false);
        };
    }

    private static mark(live: boolean): void {
        for (const embed of document.querySelectorAll("embed.page-frame"))
            embed.toggleAttribute("data-live-resize", live);
    }

    // #endregion
}
