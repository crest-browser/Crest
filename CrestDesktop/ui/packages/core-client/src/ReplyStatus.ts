import { readRejection } from "@crest/contracts";

import { CoreFailure } from "./CoreFailure";
import { CoreRejection } from "./CoreRejection";
import { type CoreReply, CoreStatus } from "./CoreTransport";
import { UnreadableReply } from "./UnreadableReply";

/**
 * How the core answered a transport call (`crest_status_t`): succeeded (`ok`),
 * refused by a domain rule (`rejected`), or failed unexpectedly (`failed`).
 */
export class ReplyStatus {
    // #region Static Variables

    /** The call succeeded and its bytes carry the expected payload. */
    public static readonly ok = new ReplyStatus(
        CoreStatus.ok,
        () => {},
        () => {},
    );

    /** The core refused the call with a wire-encoded `Rejection`. */
    public static readonly rejected = new ReplyStatus(
        CoreStatus.rejected,
        (reply, what) => {
            throw new CoreRejection(UnreadableReply.read(what, reply.bytes, readRejection));
        },
        (reply, what) => {
            throw new CoreFailure(reply.status, what);
        },
    );

    /** Any status other than OK or a domain rejection: a caller or build bug. */
    public static readonly failed = new ReplyStatus(
        null,
        (reply, what) => {
            throw new CoreFailure(reply.status, what);
        },
        (reply, what) => {
            throw new CoreFailure(reply.status, what);
        },
    );

    /** Every reply status the core client distinguishes. */
    public static readonly all: readonly ReplyStatus[] = [ReplyStatus.ok, ReplyStatus.rejected, ReplyStatus.failed];

    private static readonly byCode: ReadonlyMap<number, ReplyStatus> = new Map<number, ReplyStatus>([
        [CoreStatus.ok, ReplyStatus.ok],
        [CoreStatus.rejected, ReplyStatus.rejected],
    ]);

    // #endregion

    // #region Variables

    /** The wire `crest_status_t` code for a known status, or null for any other failure code. */
    public readonly code: number | null;
    private readonly onRejectable: (reply: CoreReply, what: string) => void;
    private readonly onDirect: (reply: CoreReply, what: string) => void;

    /** Whether this status represents `CoreStatus.ok`. */
    public get isOk(): boolean {
        return this === ReplyStatus.ok;
    }

    // #endregion

    // #region Constructors

    private constructor(
        code: number | null,
        onRejectable: (reply: CoreReply, what: string) => void,
        onDirect: (reply: CoreReply, what: string) => void,
    ) {
        this.code = code;
        this.onRejectable = onRejectable;
        this.onDirect = onDirect;
    }

    // #endregion

    // #region Actions - Checking

    /** Resolves the status member for a raw `crest_status_t` code. */
    public static from(status: number): ReplyStatus {
        return ReplyStatus.byCode.get(status) ?? ReplyStatus.failed;
    }

    /** Validates a call that may answer OK or a domain rejection, throwing otherwise. */
    public verify(reply: CoreReply, what: string): void {
        this.onRejectable(reply, what);
    }

    /** Validates a call where any non-OK status is a `CoreFailure`, throwing otherwise. */
    public verifyOk(reply: CoreReply, what: string): void {
        this.onDirect(reply, what);
    }

    // #endregion
}
