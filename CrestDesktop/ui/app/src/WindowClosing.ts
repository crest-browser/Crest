import { ClosePrivateWindowWorkspace, CloseWindow, CloseWorkspace, ReleasePage, RememberWindowsForLaunch } from "@crest/contracts";
import type { CrestCore, ShellCloseReason, ShellTransport } from "@crest/core-client";

import type { Session } from "./Session";
import { Quitting } from "./shell/Quitting";

/**
 * However a window is asked to close (its button, Alt+F4, the taskbar), the
 * shell asks the interface first (`onCloseRequested`), and the core hears
 * before the window goes. A window whose interface does not answer closes
 * after a moment anyway. Closing the last window quits Crest, as it does a
 * Windows app, so when the person closed it the window first asks as
 * quitting does (`Quitting`), and once the core allows it every window
 * closes with the others.
 */
export class WindowClosing {
    // #region Variables

    private readonly session: Session;
    private readonly shell: ShellTransport;

    // #endregion

    // #region Constructors

    public constructor(session: Session, shell: ShellTransport) {
        this.session = session;
        this.shell = shell;
    }

    // #endregion

    // #region Actions - Browser Windows

    /**
     * A browser window's pages go for good, as a closing Mac window lets its
     * tabs' pages go, so the engine never closes them by itself, which would
     * close their tabs. Then the last browser window remembers every saved
     * window for the next launch, as quitting the Mac app does, and any other
     * window closes for good. The window goes either way.
     */
    public throughCore(): void {
        this.shell.onCloseRequested = (last, stack, pages, reason): void => {
            if (this.session.closing.current) return;
            // A window still showing Setup has opened nothing for the core to close;
            // the unfinished draft starts over at the next launch, as on the Mac.
            if (this.session.setup.current) {
                this.session.closing.current = true;
                void this.shell.close();
                return;
            }
            if (this.asksToQuit(last, reason)) return;
            this.session.closing.current = true;
            void this.releaseWindow(last, stack, pages)
                .catch(() => undefined)
                .finally(() => void this.shell.close());
        };
    }

    private async releaseWindow(last: boolean, stack: readonly string[], pages: readonly string[]): Promise<void> {
        // Dispatch every step even if one page's reply is lost. The host
        // processes these requests in the order the interface sends them.
        void this.releasePages(pages);
        await this.session.core.send(
            last
                ? RememberWindowsForLaunch({ windowIds: stack.map((id) => id.toLowerCase()) })
                : CloseWindow({ windowId: this.session.windowId }),
        );
    }

    // #endregion

    // #region Actions - Private Browsing

    /**
     * Closing the private window ends private browsing, as the Mac's
     * `privateWindowClosed` does: its pages go, and the core forgets the
     * window and the workspace, whose Quick Windows' pages go with it, so the
     * next private window starts afresh; the engine lets go of the profiles
     * of its Spaces once the window has gone. Nothing of it is remembered for
     * the next launch. It is the last window only when no browser window
     * stays open, and only then does closing it quit Crest.
     */
    public endingPrivateBrowsing(): void {
        this.shell.onCloseRequested = (_last, stack, _pages, reason): void => {
            if (this.session.closing.current || this.asksToQuit(stack.length === 0, reason)) return;
            this.session.closing.current = true;
            void WindowClosing.endPrivateBrowsing(this.shell, this.session.core, this.session.shellWindowId);
        };
    }

    /** Ends the core's private session even during a boot that did not finish. */
    public static async endPrivateBrowsing(
        shell: ShellTransport,
        core: CrestCore | null,
        windowId: string,
    ): Promise<void> {
        if (core) {
            const close = ClosePrivateWindowWorkspace({ windowId });
            // The core operation is idempotent, including after a lost response.
            await core
                .send(close)
                .catch(() => core.send(close))
                .catch(() => undefined);
        }
        await shell.close().catch(() => undefined);
    }

    // #endregion

    // #region Actions - Blank Windows

    /** Closing a blank window discards its records and leaves its borrowed profile in use. */
    public endingBorrowedWorkspace(): void {
        const { core, workspaceId, closing } = this.session;
        const stop = core.state.subscribe(() => {
            if (closing.current || core.state.workspaces.has(workspaceId)) return;
            stop();
            closing.current = true;
            void this.shell.close();
        });
        this.shell.onCloseRequested = (_last, _stack, pages): void => {
            stop();
            closing.current = true;
            void this.closeWorkspace(pages)
                .catch(() => undefined)
                .finally(() => void this.shell.close());
        };
    }

    private async closeWorkspace(pages: readonly string[]): Promise<void> {
        const { core, windowId, workspaceId } = this.session;
        await this.releasePages(pages);
        await core.send(CloseWindow({ windowId }));
        await core.send(CloseWorkspace({ workspaceId }));
    }

    // #endregion

    // #region Actions - Quitting

    /**
     * When the person closed the last window, which quits Crest, the window
     * holds its close while it asks (`Quitting`); answers whether it did.
     * Once a quit is allowed, the closes that follow never ask again.
     */
    private asksToQuit(lastWindow: boolean, reason: ShellCloseReason): boolean {
        if (!lastWindow || !reason.asksPerson) return false;
        void Quitting.of(this.session)
            .closeLastWindow()
            .catch((error: unknown) => console.error(error));
        return true;
    }

    // #endregion

    // #region Actions - Pages

    private async releasePages(pages: readonly string[]): Promise<void> {
        await Promise.allSettled(
            pages.map((pageId) =>
                this.session.core.send(ReleasePage({ pageId: pageId.toLowerCase(), keepsState: false })),
            ),
        );
    }

    // #endregion
}
