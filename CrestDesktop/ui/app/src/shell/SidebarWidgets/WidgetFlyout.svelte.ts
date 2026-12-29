/** The flyout with a widget's full card, which hangs from the widget's small form. */
export class WidgetFlyout {
    // #region Variables

    /** The control it hangs from, whose press its open card leaves to it. */
    public button: HTMLButtonElement | null = $state.raw(null);

    /** Where the control stood as it was pressed, while the card is open. */
    public anchor: DOMRect | null = $state.raw(null);

    // #endregion

    // #region Actions - Opening

    /** Opens the card from the control, or closes it. */
    public toggle(): void {
        this.anchor = this.anchor ? null : (this.button?.getBoundingClientRect() ?? null);
    }

    public close(): void {
        this.anchor = null;
    }

    // #endregion
}
