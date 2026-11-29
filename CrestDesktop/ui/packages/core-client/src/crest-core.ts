import {
    type AnswerOfPageRequest,
    type AnswerOfQuery,
    type AppConfiguration,
    type Change,
    type EngineCommand,
    type EngineEvent,
    engineFingerprint,
    type EngineRegistration,
    fingerprint,
    type Intent,
    type PageRequest,
    type Query,
    readChange,
    readEngineCommand,
    readPageRequestAnswer,
    readQueryAnswer,
    readRejection,
    type Rejection,
    WireReader,
    WireWriter,
    writeAppConfiguration,
    writeEngineEvent,
    writeEngineRegistration,
    writeIntent,
    writePageRequest,
    writeQuery,
} from "@crest/contracts";

import { CoreState } from "./core-state";
import { type CoreReply, CoreStatus, type CoreTransport } from "./CoreTransport";
import { UnreadableReply } from "./UnreadableReply";

/** The rule the core refused an intent or a query with. */
export class CoreRejection extends Error {
    constructor(readonly rejection: Rejection) {
        super(`The core refused it: ${rejection.$kind}`);
    }
}

/** A status that is neither OK nor a rejection: a caller or build bug (crest_app.h). */
export class CoreFailure extends Error {
    constructor(
        readonly status: number,
        what: string,
    ) {
        super(`${what} failed with core status ${status}`);
    }
}

/** An engine binding the interface runs: it receives the core's commands for its pages. */
export interface EngineBindingHandler {
    run(command: EngineCommand, engine: RegisteredEngine): void;
}

/** An engine registered with the core, which reports what happens to its pages. */
export class RegisteredEngine {
    constructor(
        readonly handle: bigint,
        readonly core: CrestCore,
    ) {}

    report(event: EngineEvent): Promise<void> {
        return this.core.report(this, event);
    }
}

/**
 * The interface's core: it sends intents and asks queries, and keeps the read
 * model current with every change the core publishes, those an intent answers
 * with and those the core starts itself.
 */
export class CrestCore {
    // #region Variables

    readonly state = new CoreState();

    #transport: CoreTransport;
    #engines = new Map<bigint, { engine: RegisteredEngine; handler: EngineBindingHandler }>();

    // #endregion

    // #region Constructors

    private constructor(transport: CoreTransport) {
        this.#transport = transport;
        transport.onChanges = (reply) => this.#applyBatch(reply, "Drain");
        transport.onCommand = (handle, bytes) => {
            const registered = this.#engines.get(handle);
            if (!registered) return;
            registered.handler.run(readEngineCommand(new WireReader(bytes)), registered.engine);
        };
    }

    // #endregion

    // #region Actions - Starting

    static async start(transport: CoreTransport, configuration: AppConfiguration): Promise<CrestCore> {
        const core = new CrestCore(transport);
        const writer = new WireWriter();
        writeAppConfiguration(writer, configuration);
        const reply = await transport.create(fingerprint, writer.toBytes());
        if (reply.status === CoreStatus.rejected)
            throw new CoreRejection(UnreadableReply.read("Creating the core", reply.bytes, readRejection));
        if (reply.status !== CoreStatus.ok) throw new CoreFailure(reply.status, "Creating the core");
        return core;
    }

    // #endregion

    // #region Actions - Messages

    /** Sends an intent and answers the changes it published, which the read model already holds. */
    async send(intent: Intent): Promise<readonly Change[]> {
        const writer = new WireWriter();
        writeIntent(writer, intent);
        return this.#applyBatch(await this.#transport.dispatch(writer.toBytes()), intent.$kind);
    }

    /**
     * Sends an intent whose refusal changes nothing, as the Mac's sidebar
     * ignores one: what it asked of a tab or folder that went meanwhile simply
     * does not happen. Answers whether the core took it; anything but a
     * refusal is a fault worth seeing.
     */
    public async sendQuietly(intent: Intent): Promise<boolean> {
        try {
            await this.send(intent);
            return true;
        } catch (error) {
            if (error instanceof CoreRejection) return false;
            throw error;
        }
    }

    /**
     * Asks the core `question` and answers what it answered. A refusal
     * rejects as a CoreRejection for the caller to handle; an answer that
     * cannot be read is reported here, as an UnreadableReply naming the query.
     */
    async query<Q extends Query>(question: Q): Promise<AnswerOfQuery<Q>> {
        const writer = new WireWriter();
        writeQuery(writer, question);
        const reply = await this.#transport.query(writer.toBytes());
        if (reply.status === CoreStatus.rejected)
            throw new CoreRejection(UnreadableReply.read(question.$kind, reply.bytes, readRejection));
        if (reply.status !== CoreStatus.ok) throw new CoreFailure(reply.status, question.$kind);
        return UnreadableReply.read(question.$kind, reply.bytes, (reader) => readQueryAnswer(question, reader));
    }

    /**
     * Asks a page's engine for view work directly, as `EnginePage` does on the
     * Mac: reload, find, zoom, the page's icon. The core never sees it.
     */
    async request<R extends PageRequest>(request: R): Promise<AnswerOfPageRequest<R>> {
        if (!this.#transport.request)
            throw new CoreFailure(-1, `${request.$kind}: this host has no direct path to pages`);
        const writer = new WireWriter();
        writePageRequest(writer, request);
        const reply = await this.#transport.request(writer.toBytes());
        if (reply.status !== CoreStatus.ok) throw new CoreFailure(reply.status, request.$kind);
        return UnreadableReply.read(request.$kind, reply.bytes, (reader) => readPageRequestAnswer(request, reader));
    }

    // #endregion

    // #region Actions - Engines

    async registerEngine(registration: EngineRegistration, handler: EngineBindingHandler): Promise<RegisteredEngine> {
        const writer = new WireWriter();
        writeEngineRegistration(writer, registration);
        const reply = await this.#transport.registerEngine(engineFingerprint, writer.toBytes());
        if (reply.status === CoreStatus.rejected)
            throw new CoreRejection(UnreadableReply.read("Registering an engine", reply.bytes, readRejection));
        if (reply.status !== CoreStatus.ok) throw new CoreFailure(reply.status, "Registering an engine");
        const handle = new DataView(reply.bytes.buffer, reply.bytes.byteOffset).getBigUint64(0, true);
        const engine = new RegisteredEngine(handle, this);
        this.#engines.set(handle, { engine, handler });
        return engine;
    }

    /**
     * Registers the engine the host carries, Chromium's binding in Crest's own
     * Chromium, which receives the core's commands and reports by itself.
     */
    async registerNativeEngine(registration: EngineRegistration): Promise<void> {
        const writer = new WireWriter();
        writeEngineRegistration(writer, registration);
        const reply = await this.#transport.registerEngine(engineFingerprint, writer.toBytes());
        if (reply.status === CoreStatus.rejected)
            throw new CoreRejection(UnreadableReply.read("Registering the native engine", reply.bytes, readRejection));
        if (reply.status !== CoreStatus.ok) throw new CoreFailure(reply.status, "Registering the native engine");
    }

    async report(engine: RegisteredEngine, event: EngineEvent): Promise<void> {
        const writer = new WireWriter();
        writeEngineEvent(writer, event);
        const reply = await this.#transport.report(engine.handle, writer.toBytes());
        if (reply.status !== CoreStatus.ok) throw new CoreFailure(reply.status, event.$kind);
        // What the report changed waits for the next drain.
        this.#applyBatch(await this.#transport.drain(), "Drain");
        await this.#transport.endTurn();
    }

    // #endregion

    // #region Actions - Batches

    /**
     * Applies the changes `reply` carries, the core's answer to `what`, an
     * intent's kind or a drain. A refusal rejects as a CoreRejection for the
     * caller to handle; changes that cannot be read are reported here, as an
     * UnreadableReply naming `what`.
     */
    #applyBatch(reply: CoreReply, what: string): readonly Change[] {
        if (reply.status === CoreStatus.rejected)
            throw new CoreRejection(UnreadableReply.read(what, reply.bytes, readRejection));
        if (reply.status !== CoreStatus.ok) throw new CoreFailure(reply.status, what);
        const changes = UnreadableReply.read(what, reply.bytes, (reader) => reader.readList(() => readChange(reader)));
        this.state.apply(changes);
        return changes;
    }

    // #endregion
}
