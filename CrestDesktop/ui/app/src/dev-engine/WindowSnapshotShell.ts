import {
    type CoreReply,
    CoreStatus,
    ShellChannel,
    type ShellFrame,
    type ShellHostReceiver,
    ShellRequest,
    ShellTransport,
} from "@crest/core-client";

// #region Types

/** The global installed only for the harness's window-frame scenes. */
interface WindowSnapshotHost {
    crestWindowSnapshotShell?: WindowSnapshotShell;
}

// #endregion

/** Stands in for the native window channel after the harness finishes Setup. */
export class WindowSnapshotShell extends ShellChannel {
    // #region Static Variables

    /** The shell acknowledged a window or shortcut action. */
    private static readonly acknowledged: CoreReply = { status: CoreStatus.ok, bytes: new Uint8Array() };

    /** The system draws no picture of a download's file here, carries none out, and cannot tell which files are there. */
    private static readonly noPicture: CoreReply = { status: CoreStatus.empty, bytes: new Uint8Array() };

    /** The calls about downloads' files, which the stand-in answers with nothing. */
    private static readonly fileRequests: readonly ShellRequest[] = [
        ShellRequest.downloadPicture,
        ShellRequest.dragDownloadFile,
        ShellRequest.downloadFilesPresent,
    ];

    /** There are no launch addresses for the fixture window to open. */
    private static readonly noLaunchOpens: CoreReply = {
        status: CoreStatus.ok,
        bytes: new TextEncoder().encode('{"urls":[],"stack":[]}'),
    };

    // #endregion

    // #region Variables

    /** The window transport that accepts the stand-in's frame notifications. */
    public readonly transport: ShellTransport;

    /** Whether the harness needs a simulated surface ID for an embedded page. */
    private readonly embedsPages: boolean;

    /** The latest window action requested through the transport. */
    public windowAction: string | undefined;

    // #endregion

    // #region Constructors

    /** Connects a shell transport that sends nothing to the browser's native bridge. */
    private constructor(embedsPages: boolean) {
        super();
        this.embedsPages = embedsPages;
        this.transport = new ShellTransport(this);
    }

    // #endregion

    // #region Actions - Channel

    /** Publishes the stand-in only in the window-frame snapshot session. */
    public static install(embedsPages = false): WindowSnapshotShell {
        return ((globalThis as WindowSnapshotHost).crestWindowSnapshotShell = new WindowSnapshotShell(embedsPages));
    }

    /** Leaves the real host's callbacks alone. */
    public override bind(_receiver: ShellHostReceiver): void {}

    /** Answers the window's initial read of addresses supplied at launch. */
    public override call(request: ShellRequest): Promise<CoreReply> {
        if (request === ShellRequest.launchOpens) return Promise.resolve(WindowSnapshotShell.noLaunchOpens);
        return super.call(request);
    }

    /** Supplies an empty embed and acknowledges window and shortcut actions. */
    public override callOne(request: ShellRequest, value: string): Promise<CoreReply> {
        if (request === ShellRequest.embed && this.embedsPages) {
            return Promise.resolve({ status: CoreStatus.ok, bytes: new TextEncoder().encode(value) });
        }
        if (request === ShellRequest.window) this.windowAction = value;
        return Promise.resolve(WindowSnapshotShell.acknowledged);
    }

    /**
     * Answers that no download's file has a picture, as a host without system
     * thumbnails does, carries no file out of the window, as a host without a
     * file drag does, and cannot tell which files are still there, so every
     * one counts as there.
     */
    public override callMany(request: ShellRequest, args: readonly string[], signal?: AbortSignal): Promise<CoreReply> {
        if (WindowSnapshotShell.fileRequests.includes(request)) return Promise.resolve(WindowSnapshotShell.noPicture);
        return super.callMany(request, args, signal);
    }

    /** Updates the same frame state a native shell notification updates. */
    public setFrame(frame: Partial<ShellFrame>): void {
        this.transport.deliverWindowState({ ...this.transport.frame, ...frame });
    }

    // #endregion
}
