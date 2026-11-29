import {
    type AnswerOfPageRequest,
    type EngineCommand,
    type ExtensionActionList,
    type ExtensionIconList,
    type ExtensionIcons,
    ExtensionsListed,
    type InstalledExtension,
    type ListEngineExtensions,
    type PageRequest,
    readPageRequest,
    WireReader,
    WireWriter,
    writePageRequestAnswer,
} from "@crest/contracts";
import {
    type CoreReply,
    CoreStatus,
    type CoreTransport,
    type EngineBindingHandler,
    type RegisteredEngine,
} from "@crest/core-client";

import type { DevEngine } from "./DevEngine";

// #region Types

type RegistryCommands = {
    readonly [K in EngineCommand["$kind"]]?: (
        command: Extract<EngineCommand, { $kind: K }>,
        engine: RegisteredEngine,
    ) => void;
};

type RegistryRequests = {
    readonly [K in PageRequest["$kind"]]?: (
        request: Extract<PageRequest, { $kind: K }>,
    ) => AnswerOfPageRequest<Extract<PageRequest, { $kind: K }>>;
};

// #endregion

/** Supplies an offline extension registry to the development engine in snapshot sessions. */
export class ExtensionSnapshotFixture implements EngineBindingHandler, RegistryCommands, RegistryRequests {
    // #region Variables

    private readonly development: DevEngine;
    private readonly profiles: Map<string, readonly InstalledExtension[]>;
    private readonly installed: readonly InstalledExtension[];
    private readonly artwork: Uint8Array;
    private readonly populated: boolean;

    // #endregion

    // #region Constructors

    /** Exposes the fixture only when boot loads it for the snapshot harness. */
    public constructor(engine: DevEngine, address: URLSearchParams) {
        this.development = engine;
        this.profiles = new Map();
        this.populated = address.has("extensionSnapshotPopulated");
        this.artwork = Uint8Array.from(
            atob("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aPdQAAAAASUVORK5CYII="),
            (byte) => byte.charCodeAt(0),
        );
        const reader: InstalledExtension = {
            id: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
            name: "Quiet Reader",
            version: "1.4",
            description: "Makes articles easier to read.",
            enabled: true,
            changeable: true,
            permissions: ["Read your browsing history"],
            fromWebStore: true,
            optionsUrl: "chrome-extension://aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa/options.html",
        };
        this.installed = [
            reader,
            { ...reader, id: "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb", name: "Page Notes", enabled: false },
            {
                ...reader,
                id: "cccccccccccccccccccccccccccccccc",
                name: "A Very Long Extension Name for Organizing Research Across Several Projects",
                optionsUrl: null,
                fromWebStore: false,
                permissions: [],
            },
        ];
        Object.assign(globalThis, { crestExtensionSnapshotFixture: this });
    }

    // #endregion

    // #region Actions - Transport

    /** Runs the fixture's command or forwards it to the development engine. */
    public run(command: EngineCommand, engine: RegisteredEngine): void {
        const run = (this as RegistryCommands)[command.$kind] as
            ((command: EngineCommand, engine: RegisteredEngine) => void) | undefined;
        if (run) run.call(this, command, engine);
        else this.development.run(command, engine);
    }

    /** Replies to the fixture's direct page requests over the same page transport. */
    public carrying(transport: CoreTransport): CoreTransport {
        const request = transport.request?.bind(transport);
        if (!request) throw new Error("Expected the development engine's page transport.");
        transport.request = (bytes) => {
            const reply = this.answer(bytes);
            return reply ? Promise.resolve(reply) : request(bytes);
        };
        return transport;
    }

    private answer(bytes: Uint8Array): CoreReply | undefined {
        const request = readPageRequest(new WireReader(bytes));
        const reply = (this as RegistryRequests)[request.$kind] as
            ((request: PageRequest) => AnswerOfPageRequest<PageRequest>) | undefined;
        if (!reply) return undefined;
        const writer = new WireWriter();
        writePageRequestAnswer(request, writer, reply.call(this, request));
        return { status: CoreStatus.ok, bytes: writer.toBytes() };
    }

    // #endregion

    // #region Actions - Registry

    /** Seeds a destination profile with all or none of the fixture extensions. */
    public seed(profileId: string, populated: boolean): void {
        this.profiles.set(profileId, populated ? this.installed : []);
    }

    /** The registry answer for a profile, which the engine reports to the core. */
    public ListEngineExtensions(command: ListEngineExtensions, engine: RegisteredEngine): void {
        void engine.report(
            ExtensionsListed({ profileId: command.profileId, extensions: this.list(command.profileId) }),
        );
    }

    private list(profileId: string): readonly InstalledExtension[] {
        return this.profiles.get(profileId) ?? (this.populated ? this.installed : []);
    }

    /** Icons for the first two extensions of a profile. */
    public ExtensionIcons(request: ExtensionIcons): ExtensionIconList {
        return {
            icons: this.list(request.profileId)
                .slice(0, 2)
                .map((item) => ({ extensionId: item.id, image: this.artwork })),
        };
    }

    /** The fixture page's extension actions. */
    public PageExtensions(): ExtensionActionList {
        return {
            actions: this.populated
                ? this.installed.slice(0, 2).map((item) => ({
                      id: item.id,
                      name: item.name,
                      badge: item.enabled ? "2" : "",
                      icon: this.artwork,
                      enabled: item.enabled,
                      hasPopup: item.enabled,
                      pinned: false,
                  }))
                : [],
        };
    }

    // #endregion
}
