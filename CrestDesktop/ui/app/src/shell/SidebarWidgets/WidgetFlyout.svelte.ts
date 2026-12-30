import { untrack } from "svelte";
import type { Attachment } from "svelte/attachments";

import { PointerHold } from "../PointerHold";

/** The flyout with a widget's full card, which hangs from the widget's small form. */
export class WidgetFlyout {
    // #region Variables

    /** The control it hangs from, whose press its open card leaves to it. */
    public button: HTMLButtonElement | null = $state.raw(null);

    /** Where the control stood as it was pressed, while the card is open. */
    public anchor: DOMRect | null = $state.raw(null);

    // #endregion

    // #region Constructors

    /** While the card is open, keeps the side or bar under it out and waits for a press on the page. */
    public constructor() {
        $effect(() => {
            if (!this.anchor) return;
            return untrack(() => this.stayOpen());
        });
    }

    // #endregion

    // #region Actions - Opening

    /** Takes the button it is attached to as the control. The card goes with the control, not to the next one. */
    public hang(): Attachment<HTMLButtonElement> {
        return (button) => {
            this.button = button;
            return () => {
                this.button = null;
                this.close();
            };
        };
    }

    /** Opens the card from the control, or closes it. */
    public toggle(): void {
        this.anchor = this.anchor ? null : (this.button?.getBoundingClientRect() ?? null);
    }

    public close(): void {
        this.anchor = null;
    }

    /** A page takes the presses on it, so the keyboard going to it is what tells of one. */
    private stayOpen(): () => void {
        const release = PointerHold.widgetCard.take();
        const moved = (event: FocusEvent): void => {
            if (event.target instanceof HTMLEmbedElement) this.close();
        };
        document.addEventListener("focusin", moved);
        return () => {
            document.removeEventListener("focusin", moved);
            release();
        };
    }

    // #endregion
}
