import { type CoreReply, CoreStatus, type CoreTransport } from "./CoreTransport";
import { DefaultBrowserOutcome, type DefaultBrowserState } from "./DefaultBrowserOutcome";
import { type OwnerVerification, OwnerVerificationOutcome } from "./OwnerVerificationOutcome";
import { ReplyStatus } from "./ReplyStatus";
import { ShellChannel, type ShellHostReceiver } from "./ShellChannel";
import type { ShellNoticeKind } from "./ShellEngineNoticeKind";
import type { ShellFetchPurpose } from "./ShellFetchKind";
import type {
    ShellFetched,
    ShellFrame,
    ShellHello,
    ShellShortcut,
    ShellUpdateSettings,
    ShellWheel,
} from "./ShellModels";
import { ShellRequest } from "./ShellRequest";
import { type ShellUpdateInstall, ShellUpdateOutcome } from "./ShellUpdateOutcome";
import { type ShellWindowAction, ShellWindowCommand } from "./ShellWindowCommand";

// #region Types

interface LaunchOpensPayload {
    readonly urls?: string[];
    readonly stack?: string[];
}

interface UpdateFeedPayload {
    readonly text?: string | null;
}

// #endregion

/**
 * The bridge Crest's Chromium gives the interface it draws: the core lives
 * in the browser process, the engine is Chromium's own binding, and each
 * window's pages are surface embeds the interface places itself. Calls are
 * WebUI messages carrying the contract's bytes, base64 encoded.
 */
export class ShellTransport implements CoreTransport, ShellHostReceiver {
    // #region Variables

    /** The batch a wake drained: what the core changed on its own. */
    public onChanges?: (reply: CoreReply) => void;

    /** A command the core issued to an engine the interface registered. */
    public onCommand?: (engine: bigint, command: Uint8Array) => void;

    /** Presentation bytes pushed by Chromium's engine binding. */
    public onPresentation?: (presentation: Uint8Array) => void;

    /** A Chromium feature Crest does not offer yet, identified by its `UnavailableFeature` index. */
    public onUnavailable?: (feature: number) => void;

    /** Chromium showed a toast, such as "Link copied", which the window shows as a notice. */
    public onNotice?: (message: string, kind: ShellNoticeKind) => void;

    /** A key the shell claimed, by the command it runs. */
    public onShortcut?: (command: string) => void;

    /**
     * A focused page kept the keys of `command`, which runs on a second press;
     * null once that is over, by a second press or a key the page let go.
     */
    public onPageKept?: (command: string | null) => void;

    /**
     * The window was asked to close. `last` says no other window stays open;
     * `stack` is every window's identity, front first; `pages` are the pages
     * the window shows. The interface answers with `window("close")`, or the
     * window closes on its own after a moment.
     */
    public onCloseRequested?: (last: boolean, stack: readonly string[], pages: readonly string[]) => void;

    /** A precision touchpad's scroll over the interface, with its phases. */
    public onWheel?: (wheel: ShellWheel) => void;

    /**
     * Links and documents' file addresses another app handed Crest while it
     * runs, as Windows gave them to a launch, with how the windows stack,
     * front first. The window in use hears them.
     */
    public onOpenExternal?: (urls: readonly string[], stack: readonly string[]) => void;

    /** How much of the update being downloaded has arrived, in bytes. */
    public onUpdateProgress?: (received: number, total: number) => void;

    private readonly channel: ShellChannel;
    private readonly frameListeners = new Set<() => void>();
    private currentFrame: ShellFrame = { maximized: false, fullscreen: false, active: true };

    /** The window's state now, for drawing its buttons. */
    public get frame(): ShellFrame {
        return this.currentFrame;
    }

    // #endregion

    // #region Constructors

    /** Connects to Crest's Chromium WebUI channel and installs its host callbacks. */
    public constructor(channel: ShellChannel = new ShellChannel()) {
        this.channel = channel;
        this.channel.bind(this);
    }

    // #endregion

    // #region Actions - Availability

    /** Whether the interface runs inside Crest's Chromium. */
    public static available(): boolean {
        return ShellChannel.isAvailable();
    }

    // #endregion

    // #region Actions - Core

    /** Introduces this interface document to the shell and reads its window identity and state. */
    public async hello(): Promise<ShellHello> {
        const reply = await this.channel.call(ShellRequest.hello);
        ReplyStatus.from(reply.status).verifyOk(reply, ShellRequest.hello.name);
        const hello = this.channel.decodeJson<ShellHello>(reply.bytes);
        if (hello.frame) this.setFrame(hello.frame);
        return hello;
    }

    /** Hears every change to `frame`; answers the call that stops it. */
    public subscribeFrame(listener: () => void): () => void {
        this.frameListeners.add(listener);
        return (): void => {
            this.frameListeners.delete(listener);
        };
    }

    /** Hands the shell the keys this window binds now, replacing earlier ones. */
    public shortcuts(shortcuts: readonly ShellShortcut[]): Promise<CoreReply> {
        return this.channel.callOne(ShellRequest.shortcuts, JSON.stringify(shortcuts));
    }

    /** Creates the native core in the browser process using `fingerprint` and `configuration`. */
    public create(fingerprint: Uint8Array, configuration: Uint8Array): Promise<CoreReply> {
        return this.channel.callTwo(
            ShellRequest.create,
            this.channel.encodeBytes(fingerprint),
            this.channel.encodeBytes(configuration),
        );
    }

    /** Dispatches an encoded intent to the browser-process core. */
    public dispatch(intent: Uint8Array): Promise<CoreReply> {
        return this.channel.callOne(ShellRequest.dispatch, this.channel.encodeBytes(intent));
    }

    /** Sends an encoded query to the browser-process core. */
    public query(query: Uint8Array): Promise<CoreReply> {
        return this.channel.callOne(ShellRequest.query, this.channel.encodeBytes(query));
    }

    /** The shell drains the core itself on every wake and sends the batch. */
    public drain(): Promise<CoreReply> {
        return Promise.resolve({ status: CoreStatus.ok, bytes: Uint8Array.of(0) });
    }

    /** No-op on the shell transport, which ends each turn after its own wake drain. */
    public endTurn(): Promise<CoreReply> {
        return Promise.resolve({ status: CoreStatus.ok, bytes: new Uint8Array() });
    }

    /** Registers Chromium's native engine binding with the core. */
    public registerEngine(fingerprint: Uint8Array, registration: Uint8Array): Promise<CoreReply> {
        return this.channel.callTwo(
            ShellRequest.registerEngine,
            this.channel.encodeBytes(fingerprint),
            this.channel.encodeBytes(registration),
        );
    }

    /** Unsupported on the shell transport, where Chromium's binding reports directly. */
    public report(): Promise<CoreReply> {
        throw new Error("Chromium's binding reports to the core itself.");
    }

    /** Unsupported on the shell transport, where Chromium's binding asks directly. */
    public ask(): Promise<CoreReply> {
        throw new Error("Chromium's binding asks the core itself.");
    }

    /** A page request, answered by the page's binding at once. */
    public request(request: Uint8Array): Promise<CoreReply> {
        return this.channel.callOne(ShellRequest.request, this.channel.encodeBytes(request));
    }

    // #endregion

    // #region Actions - Window and Platform

    /** The surface embed identity of a page's contents, or empty without one. */
    public async embed(page: string): Promise<string> {
        const reply = await this.channel.callOne(ShellRequest.embed, page);
        return this.channel.decodeText(reply.bytes);
    }

    /** Acts on this window, or opens a new one. */
    public window(action: ShellWindowAction): Promise<CoreReply> {
        return this.channel.callOne(ShellRequest.window, action);
    }

    /**
     * Where the file of the download `prompt` asks about goes: the Downloads
     * folder under a name no file has, or the person's choice in the system's
     * Save dialog when `asks`. Null when they cancel or no folder takes it;
     * `taken` when another window already answers the question.
     */
    public async downloadDestination(
        prompt: string,
        suggestedFilename: string,
        asks: boolean,
    ): Promise<{ readonly path: string | null } | { readonly taken: true }> {
        const reply = await this.channel.callMany(ShellRequest.downloadDestination, [
            prompt,
            suggestedFilename,
            asks ? "1" : "0",
        ]);
        if (!ReplyStatus.from(reply.status).isOk) return { path: null };
        return this.channel.decodeJson<{ readonly path: string | null } | { readonly taken: true }>(reply.bytes);
    }

    /**
     * Fetches `address`, an https address, as text, the way the Mac app
     * downloads filter lists and search suggestions: without cookies or stored
     * credentials, through no cache, following redirects only to https
     * addresses, and sending the validators of a copy already held. `purpose`
     * says which it is, which the engine's request policy tells apart: only
     * suggestions, which the person directs, may reach Google.
     */
    public async fetchText(
        address: string,
        purpose: ShellFetchPurpose,
        entityTag: string | null = null,
        lastModified: string | null = null,
    ): Promise<ShellFetched> {
        const reply = await this.channel.callMany(ShellRequest.fetchText, [
            address,
            entityTag ?? "",
            lastModified ?? "",
            purpose,
        ]);
        if (!ReplyStatus.from(reply.status).isOk) {
            return { status: 0, text: null, entityTag: null, lastModified: null, tooLarge: false };
        }
        return this.channel.decodeJson<ShellFetched>(reply.bytes);
    }

    /**
     * Runs the action of the extension `extensionId` for the page `pageId`, as
     * a click on its button does, opening its popup beside
     * `anchor`, the button's place in the interface.
     */
    public async runExtension(
        extensionId: string,
        pageId: string,
        anchor: { x: number; y: number; width: number; height: number },
    ): Promise<{ readonly ran: boolean; readonly popup: boolean; readonly panel: boolean }> {
        const reply = await this.channel.callMany(ShellRequest.runExtension, [
            extensionId,
            pageId,
            String(anchor.x),
            String(anchor.y),
            String(anchor.width),
            String(anchor.height),
        ]);
        if (!ReplyStatus.from(reply.status).isOk) return { ran: false, popup: false, panel: false };
        return this.channel.decodeJson<{ readonly ran: boolean; readonly popup: boolean; readonly panel: boolean }>(
            reply.bytes,
        );
    }

    /**
     * Asks Windows Hello, over this window, whether the device's owner is here,
     * giving `reason`, as the Mac asks LocalAuthentication to unlock a Space:
     * verified; canceled, when the person dismissed it or ran out of tries;
     * busy, while another verification is up; or unavailable, where Windows
     * Hello is missing, not set up or not allowed, or the engine can't ask.
     * Aborting drops Crest’s wait and any eventual reply.
     */
    public async verifyOwner(reason: string, signal?: AbortSignal): Promise<OwnerVerification> {
        const reply = await this.channel.callOne(ShellRequest.verifyOwner, reason, signal);
        return OwnerVerificationOutcome.fromReply(reply, this.channel);
    }

    /**
     * Puts `text` on the clipboard. An address goes only as the core's
     * `LinkToCopy` answered it, so it leaves Crest through Super Copy.
     */
    public copy(text: string): Promise<CoreReply> {
        return this.channel.callOne(ShellRequest.copy, text);
    }

    /**
     * Shows a page's certificate chain, leaf first, as its engine answered it
     * (`PageCertificates`), in the system's own certificate dialog.
     */
    public certificate(chain: readonly Uint8Array[]): Promise<CoreReply> {
        return this.channel.callMany(
            ShellRequest.certificate,
            chain.map((entry) => this.channel.encodeBytes(entry)),
        );
    }

    /** Opens a finished download's file in its app. */
    public openDownload(destination: string): Promise<CoreReply> {
        return this.channel.callOne(ShellRequest.openDownload, destination);
    }

    /** Shows a finished download's file in its folder. */
    public showDownload(destination: string): Promise<CoreReply> {
        return this.channel.callOne(ShellRequest.showDownload, destination);
    }

    /** Makes this launch's first window the saved window `window`. */
    public adoptWindow(window: string): Promise<CoreReply> {
        return this.channel.callTwo(ShellRequest.window, ShellWindowCommand.adopt.name, window);
    }

    /** Reopens the saved window `window` behind this one. */
    public reopenWindow(window: string): Promise<CoreReply> {
        return this.channel.callTwo(ShellRequest.window, ShellWindowCommand.reopen.name, window);
    }

    /** Brings the open window `window` in front of the others, and Crest with it. */
    public focusWindow(window: string): Promise<CoreReply> {
        return this.channel.callTwo(ShellRequest.window, ShellWindowCommand.focus.name, window);
    }

    /**
     * Takes the links and documents a launch brought before a window could
     * open them, with how the windows stack, front first. From then on, while
     * this is the window in use, it hears the next ones in `onOpenExternal`.
     * An engine that predates this answers none.
     */
    public async takeLaunchOpens(): Promise<{ readonly urls: readonly string[]; readonly stack: readonly string[] }> {
        const reply = await this.channel.call(ShellRequest.launchOpens);
        if (!ReplyStatus.from(reply.status).isOk) return { urls: [], stack: [] };
        const answer = this.channel.decodeJson<LaunchOpensPayload>(reply.bytes);
        return { urls: answer.urls ?? [], stack: answer.stack ?? [] };
    }

    /**
     * Whether Windows opens links in Crest, as the engine reads Windows'
     * choice for http and https. Null where the engine can't ask.
     */
    public async defaultBrowser(): Promise<DefaultBrowserState | null> {
        const reply = await this.channel.call(ShellRequest.defaultBrowser);
        return DefaultBrowserOutcome.fromReply(reply, this.channel);
    }

    /**
     * Opens Windows' Default apps settings on Crest's own page, where the
     * person makes Crest their browser; Windows lets no app do it for them.
     * Answers whether the settings opened.
     */
    public async openDefaultApps(): Promise<boolean> {
        const reply = await this.channel.call(ShellRequest.openDefaultApps);
        return ReplyStatus.from(reply.status).isOk;
    }

    /** This installed build's update settings, or null where Crest isn't installed. */
    public async updateSettings(): Promise<ShellUpdateSettings | null> {
        const reply = await this.channel.call(ShellRequest.updateSettings);
        if (!ReplyStatus.from(reply.status).isOk) return null;
        const settings = this.channel.decodeJson<Partial<ShellUpdateSettings>>(reply.bytes);
        return typeof settings.version === "string" &&
            typeof settings.build === "number" &&
            typeof settings.channel === "string" &&
            typeof settings.feedBase === "string"
            ? (settings as ShellUpdateSettings)
            : null;
    }

    /**
     * The update feed `name` (such as `appcast-windows.xml`) from the folder
     * the installed build's feeds are in, as text, or null when it didn't
     * arrive.
     */
    public async updateFeed(name: string): Promise<string | null> {
        const reply = await this.channel.callOne(ShellRequest.updateFeed, name);
        if (!ReplyStatus.from(reply.status).isOk) return null;
        const { text } = this.channel.decodeJson<UpdateFeedPayload>(reply.bytes);
        return text ?? null;
    }

    /**
     * Downloads the installer at `url`, checks that it is `length` bytes and
     * carries `signature`, the Ed25519 signature of the key the installed build
     * trusts, then runs it and quits Crest, which the installer opens again.
     * `onUpdateProgress` hears the download.
     */
    public async installUpdate(url: string, length: number, signature: string): Promise<ShellUpdateInstall> {
        const reply = await this.channel.callMany(ShellRequest.installUpdate, [url, String(length), signature]);
        return ShellUpdateOutcome.fromReply(reply, this.channel);
    }

    // #endregion

    // #region Actions - Receiving

    /** Forwards a core-initiated change batch from the shell. */
    public deliverChanges(reply: CoreReply): void {
        this.onChanges?.(reply);
    }

    /** Forwards engine presentation bytes from the shell. */
    public deliverPresentation(bytes: Uint8Array): void {
        this.onPresentation?.(bytes);
    }

    /** Forwards an unavailable-feature notification from the shell. */
    public deliverUnavailable(feature: number): void {
        this.onUnavailable?.(feature);
    }

    /** Updates the cached window frame state and notifies subscribed listeners. */
    public deliverWindowState(state: ShellFrame): void {
        this.setFrame(state);
    }

    /** Forwards a claimed keyboard shortcut command from the shell. */
    public deliverShortcut(command: string): void {
        this.onShortcut?.(command);
    }

    /** Forwards a page-kept shortcut hint update from the shell. */
    public deliverPageKept(command: string | null): void {
        this.onPageKept?.(command);
    }

    /** Forwards a window close request from the shell. */
    public deliverCloseRequested(last: boolean, stack: readonly string[], pages: readonly string[]): void {
        this.onCloseRequested?.(last, stack, pages);
    }

    /** Forwards an engine toast notice from the shell. */
    public deliverNotice(message: string, kind: ShellNoticeKind): void {
        this.onNotice?.(message, kind);
    }

    /** Forwards a precision touchpad scroll phase sample from the shell. */
    public deliverWheel(wheel: ShellWheel): void {
        this.onWheel?.(wheel);
    }

    /** Forwards external URLs or files launched while Crest runs. */
    public deliverOpenExternal(urls: readonly string[], stack: readonly string[]): void {
        this.onOpenExternal?.(urls, stack);
    }

    /** Forwards update download progress from the shell. */
    public deliverUpdateProgress(received: number, total: number): void {
        this.onUpdateProgress?.(received, total);
    }

    private setFrame(frame: ShellFrame): void {
        this.currentFrame = frame;
        for (const listener of this.frameListeners) listener();
    }

    // #endregion
}
