import type { CoreReply } from "./CoreTransport";

// #region Types

/** The sink that receives each decoded frame from the development bridge WebSocket. */
export interface DevSocketReceiver {
    deliverChanges(reply: CoreReply): void;
    deliverCommand(engine: bigint, command: Uint8Array): void;
    deliverReply(id: number, reply: CoreReply): void;
}

// #endregion

/**
 * An incoming binary frame kind on the development bridge WebSocket protocol
 * (`CrestDesktop/devhost/CoreSession.cs`): core-initiated change batches (`0xf0`),
 * engine commands (`0xf1`), or replies (`op | 0x80`) to outstanding requests.
 */
export class DevSocketFrame {
    // #region Static Variables

    /** A drained batch of core-initiated changes: `[0xf0][status: i32][bytes...]`. */
    public static readonly changes = new DevSocketFrame(0xf0, (frame, view, receiver) => {
        receiver.deliverChanges({ status: view.getInt32(1, true), bytes: frame.subarray(5) });
    });

    /** A command the core issued to a registered engine: `[0xf1][engine: u64][bytes...]`. */
    public static readonly command = new DevSocketFrame(0xf1, (frame, view, receiver) => {
        receiver.deliverCommand(view.getBigUint64(1, true), frame.subarray(9));
    });

    /** A reply to an outstanding request: `[op | 0x80][id: u32][status: i32][bytes...]`. */
    public static readonly reply = new DevSocketFrame(null, (frame, view, receiver) => {
        receiver.deliverReply(view.getUint32(1, true), { status: view.getInt32(5, true), bytes: frame.subarray(9) });
    });

    /** Every incoming frame kind on the development bridge. */
    public static readonly all: readonly DevSocketFrame[] = [
        DevSocketFrame.changes,
        DevSocketFrame.command,
        DevSocketFrame.reply,
    ];

    private static readonly byTag: ReadonlyMap<number, DevSocketFrame> = new Map<number, DevSocketFrame>([
        [0xf0, DevSocketFrame.changes],
        [0xf1, DevSocketFrame.command],
    ]);

    // #endregion

    // #region Variables

    /** The leading wire opcode byte for push frames, or null for request replies (`op | 0x80`). */
    public readonly tag: number | null;
    private readonly delivery: (frame: Uint8Array, view: DataView, receiver: DevSocketReceiver) => void;

    // #endregion

    // #region Constructors

    private constructor(
        tag: number | null,
        delivery: (frame: Uint8Array, view: DataView, receiver: DevSocketReceiver) => void,
    ) {
        this.tag = tag;
        this.delivery = delivery;
    }

    // #endregion

    // #region Actions - Dispatch

    /** Selects the frame kind for the leading opcode byte `tag`, defaulting to a request reply. */
    public static forTag(tag: number | undefined): DevSocketFrame {
        return (tag !== undefined ? DevSocketFrame.byTag.get(tag) : undefined) ?? DevSocketFrame.reply;
    }

    /** Decodes `frame` through `view` and delivers it to `receiver`. */
    public deliver(frame: Uint8Array, view: DataView, receiver: DevSocketReceiver): void {
        this.delivery(frame, view, receiver);
    }

    // #endregion
}
