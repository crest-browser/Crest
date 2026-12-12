import { AppMenu, SetupLabel } from "@crest/contracts";

import { SpecialKey } from "../core/SpecialKey";
import type { Session } from "../Session";
import { SoftwareUpdates } from "../updates/SoftwareUpdates.svelte";
import { WindowNotices } from "../WindowNotices";
import type { CoreMenuPresenter } from "./ContextMenu/CoreMenuPresenter";
import type { WindowCommandContext } from "./WindowCommandContext";
import type { WindowEditing } from "./WindowEditing";

/**
 * The window's application menu, which Windows has in place of the Mac's
 * menu bar: the core's `AppMenu`, opened from Crest's mark
 * by a click, Enter, Space or Down Arrow on it, or by Alt pressed
 * and let go on its own, as Windows apps open theirs. Opened from the
 * keyboard, its first row is highlighted. Alt closes it again while it shows.
 */
export class WindowAppMenu {
    // #region Static Variables

    /** How far below the button the menu opens. */
    private static readonly gap = 4;

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly presenter: CoreMenuPresenter;
    private readonly context: WindowCommandContext;
    private readonly editing: WindowEditing;
    private readonly revealAnchor: () => Promise<boolean> | undefined;

    /** The button that opens the menu, while it is on screen. */
    public button = $state.raw<HTMLButtonElement | null>(null);

    /** Whether the menu shows, which the button shows too. */
    public isOpen = $state(false);
    private showing: AbortController | null = null;

    /** What the button is called, to assistive technologies and in its tooltip: the product's name. */
    public readonly label = "Crest";

    // #endregion

    // #region Constructors

    public constructor(
        session: Session,
        presenter: CoreMenuPresenter,
        context: WindowCommandContext,
        editing: WindowEditing,
        revealAnchor: () => Promise<boolean> | undefined,
    ) {
        this.session = session;
        this.presenter = presenter;
        this.context = context;
        this.editing = editing;
        this.revealAnchor = revealAnchor;
    }

    // #endregion

    // #region Actions - Opening

    /** Follows the menu button when its home changes with the title bar setting. */
    public followButton(button: HTMLButtonElement): () => void {
        this.button = button;
        return () => {
            if (this.button === button) this.button = null;
        };
    }

    /**
     * The Edit menu acts on what had the keyboard before the button takes it.
     */
    public pointerDown(): void {
        if (!this.isOpen) this.editing.remember();
    }

    /** The button was clicked, or pressed with Enter or Space, which highlights the menu's first row. */
    public click(event: MouseEvent): void {
        const fromKeyboard = event.detail === 0;
        if (fromKeyboard) this.editing.remember();
        void this.open(fromKeyboard);
    }

    /**
     * Down Arrow opens the menu with its first row highlighted, as a menu button does.
     */
    public keyDown(event: KeyboardEvent & { currentTarget: HTMLButtonElement }): void {
        if (!SpecialKey.downArrow.matches(event) || this.isOpen) return;
        event.preventDefault();
        this.editing.remember();
        void this.open(true);
    }

    /** Alt pressed and let go on its own: opens the menu with its first row highlighted, or closes it while it shows. */
    public async toggleFromKeyboard(): Promise<void> {
        if (this.isOpen) {
            this.showing?.abort();
            this.showing = null;
            this.isOpen = false;
            this.presenter.layer.finish(null);
            return;
        }
        this.editing.remember();
        await this.open(true, true);
    }

    private async open(highlightsFirst: boolean, revealsAnchor = false): Promise<void> {
        if (this.isOpen) return;
        const showing = new AbortController();
        this.showing = showing;
        this.isOpen = true;
        try {
            const reveal = revealsAnchor && this.revealAnchor();
            if (reveal && !(await reveal)) return;
            const button = this.button;
            if (!button?.isConnected || showing.signal.aborted) return;
            const { windowId, pageId, pageFacts } = this.context.current();
            const frame = this.session.shell?.frame;
            const updates = SoftwareUpdates.shared;
            await this.presenter.showBelow(
                button,
                AppMenu({
                    windowId,
                    pageId,
                    pageFacts,
                    canCheckForUpdates: updates.isEnabled && !updates.phase.step.isWorking,
                    isFullScreen: frame?.fullscreen ?? false,
                    isMaximized: frame?.maximized ?? false,
                }),
                WindowAppMenu.gap,
                highlightsFirst,
                {
                    get isCurrent() {
                        return !showing.signal.aborted;
                    },
                },
            );
        } catch {
            if (!showing.signal.aborted) WindowNotices.shared.postFailure(SetupLabel.unexplained.text);
        } finally {
            if (this.showing === showing) {
                this.showing = null;
                this.isOpen = false;
            }
        }
    }

    // #endregion
}
