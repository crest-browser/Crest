import { type Intent, PageMessageName, readRejection, WireReader, WireWriter, writeIntent } from "@crest/contracts";
import { CoreRejection, WireBase64 } from "@crest/core-client";

// #region Types

interface PageHost {
    readonly webkit: {
        readonly messageHandlers: {
            readonly crest: {
                postMessage(payload: [number, number, string | number]): Promise<string>;
            };
        };
    };
}

// #endregion

/** One local document. Its owner supplies snapshots and authorizes each edit. */
export class PageConnection {
    // #region Variables

    private readonly channel = (window as unknown as PageHost).webkit.messageHandlers.crest;
    private generation = 0;
    public render!: (payload: string, top: number, id: string, generation: number) => void;
    protected readonly messages = PageMessageName;

    public get core(): this {
        return this;
    }

    // #endregion

    // #region Actions - Connection

    protected receive(update: (reader: WireReader, top: number, id: string) => void): void {
        this.render = (payload, top, id, generation) => {
            this.generation = generation;
            this.decode(payload, (reader) => update(reader, top, id));
        };
    }

    protected post(message: PageMessageName, payload: string | number = ""): Promise<string> {
        return this.channel.postMessage([this.generation, message.tag, payload]);
    }

    public async exchange<T>(
        message: PageMessageName,
        request: WireWriter | Uint8Array,
        read: (reader: WireReader) => T,
    ): Promise<T> {
        return this.decode(await this.post(message, this.encode(request)), read);
    }

    protected sendID(message: PageMessageName, id: string): Promise<string> {
        const writer = new WireWriter();
        writer.writeGuid(id);
        return this.post(message, this.encode(writer));
    }

    public async send(intent: Intent): Promise<void> {
        const writer = new WireWriter();
        writeIntent(writer, intent);
        const refusal = await this.post(this.messages.edit, this.encode(writer));
        if (refusal) throw new CoreRejection(this.decode(refusal, readRejection));
    }

    private decode<T>(payload: string, read: (reader: WireReader) => T): T {
        const reader = new WireReader(WireBase64.decode(payload));
        const value = read(reader);
        reader.ensureEnd();
        return value;
    }

    protected encode(source: WireWriter | Uint8Array): string {
        return WireBase64.encode(source instanceof WireWriter ? source.toBytes() : source);
    }

    // #endregion
}
