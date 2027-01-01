import { type Intent, readRejection, WireReader, WireWriter, writeIntent } from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

// #region Types

export enum DocumentPage {
    settings = "settings",
    home = "home",
    bring = "bring",
    review = "review",
    space = "space",
    spaces = "spaces",
}

interface PageMessage {
    postMessage(payload: [number, string | number]): Promise<string>;
}

interface PageHost {
    readonly webkit: {
        readonly messageHandlers: {
            readonly edit: PageMessage;
            readonly query: PageMessage;
            readonly open: PageMessage;
            readonly menu: PageMessage;
            readonly add: PageMessage;
            readonly scan: PageMessage;
            readonly retry: PageMessage;
            readonly choose: PageMessage;
            readonly leave: PageMessage;
            readonly icon: PageMessage;
            readonly tidy: PageMessage;
            readonly more: PageMessage;
            readonly preview: PageMessage;
            readonly position: PageMessage;
            readonly check: PageMessage;
            readonly request: PageMessage;
        };
    };
}

// #endregion

/** One local document. Its owner supplies snapshots and authorizes each edit. */
export class PageConnection {
    // #region Static Variables

    public static render: (payload: string, top: number, id: string, generation: number) => void;

    // #endregion

    // #region Variables

    private readonly host = window as unknown as PageHost;
    private generation = 0;
    protected readonly messages = this.host.webkit.messageHandlers;

    public get core(): this {
        return this;
    }

    // #endregion

    // #region Actions - Connection

    protected receive(update: (reader: WireReader, top: number, id: string) => void): void {
        PageConnection.render = (payload, top, id, generation) => {
            this.generation = generation;
            const reader = this.reader(payload);
            update(reader, top, id);
            reader.ensureEnd();
        };
    }

    protected post(message: PageMessage, payload: string | number = ""): Promise<string> {
        return message.postMessage([this.generation, payload]);
    }

    public async send(intent: Intent): Promise<void> {
        const writer = new WireWriter();
        writeIntent(writer, intent);
        const refusal = await this.post(this.messages.edit, this.encode(writer));
        if (refusal) throw new CoreRejection(readRejection(this.reader(refusal)));
    }

    protected reader(payload: string): WireReader {
        return new WireReader(Uint8Array.from(atob(payload), (byte) => byte.charCodeAt(0)));
    }

    protected encode(source: WireWriter | Uint8Array): string {
        const bytes = source instanceof WireWriter ? source.toBytes() : source;
        return btoa(bytes.reduce((text, byte) => text + String.fromCharCode(byte), ""));
    }

    // #endregion
}
