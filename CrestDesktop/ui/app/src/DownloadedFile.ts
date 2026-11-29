import type { DownloadDestinationPerformer } from "@crest/contracts";
import type { ShellTransport } from "@crest/core-client";

/**
 * A finished download's saved file, which the desktop's shell hands to each
 * destination a row offers, as the Mac's `BrowserFileDestinationOpener` does:
 * one method for every `DownloadDestination`. A destination the desktop is
 * never offered is a fault in the core's offer, so its method throws.
 */
export class DownloadedFile implements DownloadDestinationPerformer {
    // #region Variables

    private readonly shell: ShellTransport;
    private readonly path: string;

    // #endregion

    // #region Constructors

    public constructor(shell: ShellTransport, path: string) {
        this.shell = shell;
        this.path = path;
    }

    // #endregion

    // #region Actions - Destinations

    /** Opens the file in the app the system chose for it. */
    public open(): void {
        void this.shell.openDownload(this.path);
    }

    /** Shows the file in its folder. */
    public revealInExplorer(): void {
        void this.shell.showDownload(this.path);
    }

    public revealInFinder(): void {
        throw new Error("The desktop is never offered DownloadDestination.revealInFinder.");
    }

    public quickLook(): void {
        throw new Error("The desktop is never offered DownloadDestination.quickLook.");
    }

    public share(): void {
        throw new Error("The desktop is never offered DownloadDestination.share.");
    }

    public files(): void {
        throw new Error("The desktop is never offered DownloadDestination.files.");
    }

    // #endregion
}
