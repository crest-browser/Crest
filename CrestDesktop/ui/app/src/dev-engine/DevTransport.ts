import type { CoreReply, CoreTransport, DevSocketTransport } from "@crest/core-client";

import type { DevPageRequests } from "./DevPageRequests";

/**
 * The development bridge as the core runs over it with the development
 * engine: intents, queries and engine traffic go over the socket to the core,
 * and what the interface asks a page directly goes to the engine's pages, as
 * the shell's bridge hands it to Chromium's binding.
 */
export class DevTransport implements CoreTransport {
    // #region Variables

    private readonly bridge: DevSocketTransport;
    private readonly pages: DevPageRequests;

    /** The batch a wake drained, which the socket delivers. */
    public get onChanges(): ((reply: CoreReply) => void) | undefined {
        return this.bridge.onChanges;
    }

    public set onChanges(listener: ((reply: CoreReply) => void) | undefined) {
        this.bridge.onChanges = listener;
    }

    /** A command the core issued an engine the interface registered, which the socket delivers. */
    public get onCommand(): ((engine: bigint, command: Uint8Array) => void) | undefined {
        return this.bridge.onCommand;
    }

    public set onCommand(listener: ((engine: bigint, command: Uint8Array) => void) | undefined) {
        this.bridge.onCommand = listener;
    }

    // #endregion

    // #region Constructors

    public constructor(bridge: DevSocketTransport, pages: DevPageRequests) {
        this.bridge = bridge;
        this.pages = pages;
    }

    // #endregion

    // #region Actions - Core

    public create(fingerprint: Uint8Array, configuration: Uint8Array): Promise<CoreReply> {
        return this.bridge.create(fingerprint, configuration);
    }

    public dispatch(intent: Uint8Array): Promise<CoreReply> {
        return this.bridge.dispatch(intent);
    }

    public query(query: Uint8Array): Promise<CoreReply> {
        return this.bridge.query(query);
    }

    public drain(): Promise<CoreReply> {
        return this.bridge.drain();
    }

    public endTurn(): Promise<CoreReply> {
        return this.bridge.endTurn();
    }

    // #endregion

    // #region Actions - Engines

    public registerEngine(fingerprint: Uint8Array, registration: Uint8Array): Promise<CoreReply> {
        return this.bridge.registerEngine(fingerprint, registration);
    }

    public report(engine: bigint, event: Uint8Array): Promise<CoreReply> {
        return this.bridge.report(engine, event);
    }

    public ask(engine: bigint, question: Uint8Array): Promise<CoreReply> {
        return this.bridge.ask(engine, question);
    }

    // #endregion

    // #region Actions - Pages

    /** A request to a page, which the development engine answers at once. */
    public request(request: Uint8Array): Promise<CoreReply> {
        return Promise.resolve(this.pages.answer(request));
    }

    // #endregion
}
