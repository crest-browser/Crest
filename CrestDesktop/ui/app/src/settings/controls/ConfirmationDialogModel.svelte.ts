/**
 * What the dialog a Settings row asks with keeps of its own, as the Mac's
 * alert lays itself out: whether its words wrap, which turns them to read
 * from the leading edge as a longer alert does, and the confirm button,
 * which takes the keyboard as the dialog opens, as an alert's default
 * button does, so Return confirms.
 */
export class ConfirmationDialogModel {
    // #region Static Variables

    /** The button that puts the question away and sends nothing. */
    public static readonly cancelTitle = "Cancel";

    // #endregion

    // #region Variables

    /** Whether the question's title or message runs over more than one line. */
    public wraps = $state(false);

    /** The button that confirms, once drawn. */
    public confirmButton = $state<HTMLElement | null>(null);

    // #endregion

    // #region Actions - Layout

    /** Follows whether the words in `body` wrap while it shows; the returned function stops. */
    public measure(body: HTMLElement): () => void {
        const observer = new ResizeObserver(() => {
            this.wraps = [...body.querySelectorAll(".sheet-title, .sheet-message")].some(
                (line) => ConfirmationDialogModel.lines(line) > 1,
            );
        });
        observer.observe(body);
        return () => observer.disconnect();
    }

    private static lines(line: Element): number {
        const height = parseFloat(getComputedStyle(line).lineHeight) || 16;
        return Math.round(line.getBoundingClientRect().height / height);
    }

    // #endregion

    // #region Actions - Focus

    /** Gives the keyboard to the confirm button rather than the dialog itself, as it opens. */
    public focusConfirm(event: Event): void {
        event.preventDefault();
        this.confirmButton?.focus();
    }

    // #endregion
}
