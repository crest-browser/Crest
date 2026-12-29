import { ChangeResponder, type WindowBroughtForward } from "@crest/contracts";
import type { ShellTransport } from "@crest/core-client";

import type { Session } from "../Session";

/**
 * Brings the window in front when the core says so: for the tab a person
 * returned to from Picture in Picture, or the question a page asks before a
 * window or Crest closes. A minimized window comes back. The window it came
 * past may still take the front back by itself, as one whose page was just
 * answered does once that page has the keyboard again: this one then returns.
 */
export class WindowForwarding extends ChangeResponder {
    // #region Static Variables

    /** How long, in milliseconds, after coming forward a lost front was taken by a window rather than a person. */
    private static readonly heldFor = 500;

    /**
     * How long, in milliseconds, the window that took the front gets to give its page the keyboard, which would bring
     * it forward once more.
     */
    private static readonly settlesAfter = 50;

    // #endregion

    // #region Variables

    private readonly session: Session;

    /** Stops watching for a lost front, while the window has just come forward. */
    private release: (() => void) | null = null;

    // #endregion

    // #region Constructors

    private constructor(session: Session) {
        super();
        this.session = session;
    }

    // #endregion

    // #region Actions - Following

    /** Follows the core for the window open over `session`, until the answer is called. */
    public static follow(session: Session): () => void {
        const forwarding = new WindowForwarding(session);
        const stop = session.core.state.subscribe((changes) => {
            for (const change of changes) forwarding.respond(change);
        });
        return () => {
            stop();
            forwarding.release?.();
        };
    }

    public override windowBroughtForward(change: WindowBroughtForward): void {
        const { shell, shellWindowId } = this.session;
        if (change.windowId !== shellWindowId || !shell || shell.frame.active) return;
        this.hold(shell);
        void shell.focusWindow().catch(() => false);
    }

    /** Returns to the front each time the window loses it, until a person could have chosen another window. */
    private hold(shell: ShellTransport): void {
        this.release?.();
        const until = performance.now() + WindowForwarding.heldFor;
        let wasActive = false;
        let returning: ReturnType<typeof setTimeout> | undefined;
        const unsubscribe = shell.subscribeFrame(() => {
            const { active } = shell.frame;
            const lost = wasActive && !active;
            wasActive = active;
            if (active) clearTimeout(returning);
            if (!lost || performance.now() >= until) return;
            returning = setTimeout(() => void shell.focusWindow().catch(() => false), WindowForwarding.settlesAfter);
        });
        this.release = (): void => {
            unsubscribe();
            clearTimeout(returning);
            this.release = null;
        };
    }

    // #endregion
}
