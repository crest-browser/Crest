import {
    type ExportFormat,
    ExportWorkspace,
    ImportSpaces,
    messageOfRejection,
    PortabilityAction,
    ReadPortabilityFile,
} from "@crest/contracts";
import { CoreRejection, type ShellTransport } from "@crest/core-client";

import type { Session } from "../Session";
import { WindowNotices } from "../WindowNotices";

// #region Types

interface PortabilityStatus {
    readonly text: string;
    readonly symbol: string;
    readonly failed: boolean;
}

// #endregion

/** Runs the file actions of the Mac's BrowserDataPortabilityModel through the core and the system dialogs. */
export class DataPortabilityModel {
    // #region Variables

    private readonly session: Session;
    private pending = $state(false);
    private progress = $state("");

    public readonly actions = PortabilityAction.all;
    public readonly progressMessage = $derived(this.progress);
    public status = $state<PortabilityStatus | null>(null);

    public get isBusy(): boolean {
        return this.pending || this.session.shell === null;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
    }

    // #endregion

    // #region Actions - Files

    /** Offers the system file panel and reports the result in the section's status row. */
    public async run(action: PortabilityAction): Promise<void> {
        const shell = this.session.shell;
        if (!shell || this.pending) return;
        this.pending = true;
        try {
            const format = action.exportFormat;
            if (!format) {
                await this.open(shell, action);
                return;
            }
            const message = await this.save(shell, action, format);
            if (message) this.status = { text: message, symbol: "checkmark.circle", failed: false };
        } catch (error) {
            const reason = error instanceof CoreRejection ? messageOfRejection(error.rejection) : null;
            this.status = {
                text: reason ?? action.failureMessage,
                symbol: "exclamationmark.triangle.fill",
                failed: true,
            };
        } finally {
            this.progress = "";
            this.pending = false;
        }
    }

    private async save(shell: ShellTransport, action: PortabilityAction, format: ExportFormat): Promise<string | null> {
        const { core, workspaceId } = this.session;
        this.status = null;
        this.progress = action.progressMessage;
        const document = await core.query(ExportWorkspace({ workspaceId, format }));
        this.progress = "";
        const saved = await shell.saveFile(
            format.fileName,
            action.fileDescription,
            action.fileExtension,
            document.contents,
        );
        if (!saved.saved && saved.path !== null) throw new Error(action.failureMessage);
        return saved.saved ? format.savedMessage : null;
    }

    private async open(shell: ShellTransport, action: PortabilityAction): Promise<void> {
        const extensions = action.alternateExtension
            ? [action.fileExtension, action.alternateExtension]
            : [action.fileExtension];
        const [address] = await shell.openFiles(action.title, [{ description: action.fileDescription, extensions }]);
        if (!address) return;
        this.status = null;
        this.progress = action.progressMessage;
        const { core, workspaceId, windowId } = this.session;
        const imported = await core.query(ReadPortabilityFile({ action, address }));
        await core.send(ImportSpaces({ workspaceId, windowId, spaces: imported.spaces }));
        // Import switches to the first new Space, so the message follows the window out of Settings.
        WindowNotices.shared.post({ message: imported.message, symbol: "checkmark.circle" });
    }

    // #endregion
}
