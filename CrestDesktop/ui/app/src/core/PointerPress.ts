/** A primary pointer gesture that began and ended over the same control. */
export class PointerPress {
    // #region Variables

    private target: Element | null = null;
    private pointerId: number | null = null;

    // #endregion

    // #region Actions - Pressing

    /** Records the element that received the primary press. */
    public begin(event: PointerEvent): void {
        if (!event.isPrimary || event.button !== 0) return;
        this.target = event.currentTarget instanceof Element ? event.currentTarget : null;
        this.pointerId = event.pointerId;
    }

    /** Takes the gesture once, provided the release still hits the original control. */
    public end(event: PointerEvent): boolean {
        if (event.pointerId !== this.pointerId || event.button !== 0) return false;
        const target = this.target;
        this.cancel();
        return (
            target !== null &&
            target === event.currentTarget &&
            target.contains(document.elementFromPoint(event.clientX, event.clientY))
        );
    }

    /** Drops a gesture that was canceled. */
    public cancel(): void {
        this.target = null;
        this.pointerId = null;
    }

    // #endregion
}
