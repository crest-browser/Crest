import type { CoreReply, CoreTransport } from "./CoreTransport";
import { DevSocketFrame, type DevSocketReceiver } from "./DevSocketFrame";
import { DevSocketOperation } from "./DevSocketOperation";

// #region Types

interface PendingRequest {
    readonly resolve: (reply: CoreReply) => void;
    readonly reject: (error: Error) => void;
}

// #endregion

/**
 * The development bridge (`CrestDesktop/devhost`): the native core in a local
 * process, reached over a WebSocket, so the interface runs in any browser.
 */
export class DevSocketTransport implements CoreTransport, DevSocketReceiver {
    // #region Variables

    /** The batch a wake drained: what the core changed on its own. */
    public onChanges?: (reply: CoreReply) => void;

    /** A command the core issued to an engine the interface registered. */
    public onCommand?: (engine: bigint, command: Uint8Array) => void;

    private readonly socket: WebSocket;
    private readonly opened: Promise<void>;
    private readonly pending = new Map<number, PendingRequest>();
    private nextId = 1;
    private lost: Error | undefined;

    // #endregion

    // #region Constructors

    /** Opens a binary WebSocket to the local core bridge at `url`. */
    public constructor(url: string) {
        this.socket = new WebSocket(url);
        this.socket.binaryType = "arraybuffer";
        this.opened = new Promise<void>((resolve, reject) => {
            this.socket.addEventListener("open", () => resolve(), { once: true });
            this.socket.addEventListener("error", () => reject(new Error(`Cannot reach the core bridge at ${url}`)), {
                once: true,
            });
        });
        this.socket.addEventListener("message", (event) => this.receive(new Uint8Array(event.data as ArrayBuffer)));
        // A lost bridge answers nothing more, so what is outstanding fails rather
        // than waiting forever. Nothing is replayed: the core may already have
        // applied a dispatch it had no chance to answer.
        this.socket.addEventListener("close", () => this.lose(new Error(`Lost the core bridge at ${url}`)), {
            once: true,
        });
    }

    // #endregion

    // #region Actions - Core

    /** Lets the local launcher know the comparison window finished opening. */
    public comparisonReady(): void {
        this.socket.send("comparison-ready");
    }

    /** Creates the core app on the bridge using `fingerprint` and `configuration`. */
    public create(fingerprint: Uint8Array, configuration: Uint8Array): Promise<CoreReply> {
        return this.sendPrefixed(DevSocketOperation.create, fingerprint, configuration);
    }

    /** Dispatches an encoded intent to the core. */
    public dispatch(intent: Uint8Array): Promise<CoreReply> {
        return this.sendPayload(DevSocketOperation.dispatch, intent);
    }

    /** Sends an encoded query to the core. */
    public query(query: Uint8Array): Promise<CoreReply> {
        return this.sendPayload(DevSocketOperation.query, query);
    }

    /** Drains pending changes produced asynchronously by the core. */
    public drain(): Promise<CoreReply> {
        return this.sendEmpty(DevSocketOperation.drain);
    }

    /** Signals the end of a host turn on the core. */
    public endTurn(): Promise<CoreReply> {
        return this.sendEmpty(DevSocketOperation.endTurn);
    }

    // #endregion

    // #region Actions - Engines

    /** Registers an engine binding with `fingerprint` and `registration`. */
    public registerEngine(fingerprint: Uint8Array, registration: Uint8Array): Promise<CoreReply> {
        return this.sendPrefixed(DevSocketOperation.registerEngine, fingerprint, registration);
    }

    /** Reports an encoded engine event for `engine`. */
    public report(engine: bigint, event: Uint8Array): Promise<CoreReply> {
        return this.sendEngine(DevSocketOperation.report, engine, event);
    }

    /** Sends an encoded engine question for `engine`. */
    public ask(engine: bigint, question: Uint8Array): Promise<CoreReply> {
        return this.sendEngine(DevSocketOperation.ask, engine, question);
    }

    // #endregion

    // #region Actions - Receiving

    /** Delivers a core-initiated change batch received from the bridge. */
    public deliverChanges(reply: CoreReply): void {
        this.onChanges?.(reply);
    }

    /** Delivers a core-issued engine command received from the bridge. */
    public deliverCommand(engine: bigint, command: Uint8Array): void {
        this.onCommand?.(engine, command);
    }

    /** Resolves the outstanding request identified by `id` with `reply`. */
    public deliverReply(id: number, reply: CoreReply): void {
        const request = this.pending.get(id);
        this.pending.delete(id);
        request?.resolve(reply);
    }

    private async sendEmpty(operation: DevSocketOperation): Promise<CoreReply> {
        await this.opened;
        if (this.lost) throw this.lost;
        const id = this.nextId++;
        return this.enqueue(id, operation.frameEmpty(id));
    }

    private async sendPayload(operation: DevSocketOperation, payload: Uint8Array): Promise<CoreReply> {
        await this.opened;
        if (this.lost) throw this.lost;
        const id = this.nextId++;
        return this.enqueue(id, operation.framePayload(id, payload));
    }

    private async sendPrefixed(
        operation: DevSocketOperation,
        fingerprint: Uint8Array,
        payload: Uint8Array,
    ): Promise<CoreReply> {
        await this.opened;
        if (this.lost) throw this.lost;
        const id = this.nextId++;
        return this.enqueue(id, operation.framePrefixed(id, fingerprint, payload));
    }

    private async sendEngine(operation: DevSocketOperation, engine: bigint, payload: Uint8Array): Promise<CoreReply> {
        await this.opened;
        if (this.lost) throw this.lost;
        const id = this.nextId++;
        return this.enqueue(id, operation.frameEngine(id, engine, payload));
    }

    private enqueue(id: number, frame: Uint8Array<ArrayBuffer>): Promise<CoreReply> {
        return new Promise<CoreReply>((resolve, reject) => {
            this.pending.set(id, { resolve, reject });
            this.socket.send(frame);
        });
    }

    private lose(error: Error): void {
        this.lost = error;
        const pending = [...this.pending.values()];
        this.pending.clear();
        for (const request of pending) request.reject(error);
    }

    private receive(frame: Uint8Array): void {
        const view = new DataView(frame.buffer, frame.byteOffset, frame.byteLength);
        DevSocketFrame.forTag(frame[0]).deliver(frame, view, this);
    }

    // #endregion
}
