import { type Intent, readRejection, WireReader, WireWriter, writeIntent } from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

// #region Types

interface PageMessage {
    postMessage(payload: string): Promise<string>;
}

interface PageHost {
    readonly webkit: {
        readonly messageHandlers: {
            readonly edit: PageMessage;
            readonly preview: PageMessage;
            readonly position: { postMessage(top: number): void };
            readonly check: PageMessage;
            readonly request: PageMessage;
        };
    };
    renderPage?: (payload: string, top: number, id: string) => void;
}

// #endregion

/** One local document. Its owner supplies snapshots and authorizes each edit. */
export class PageConnection {
    // #region Variables

    private readonly host = window as unknown as PageHost;
    protected readonly messages = this.host.webkit.messageHandlers;

    public get core(): this {
        return this;
    }

    // #endregion

    // #region Actions - Connection

    protected receive(update: (reader: WireReader, top: number, id: string) => void): void {
        this.host.renderPage = (payload, top, id) => {
            const reader = this.reader(payload);
            update(reader, top, id);
            reader.ensureEnd();
        };
    }

    public async send(intent: Intent): Promise<void> {
        const writer = new WireWriter();
        writeIntent(writer, intent);
        const refusal = await this.messages.edit.postMessage(this.encode(writer));
        if (refusal) throw new CoreRejection(readRejection(this.reader(refusal)));
    }

    protected reader(payload: string): WireReader {
        return new WireReader(Uint8Array.from(atob(payload), (byte) => byte.charCodeAt(0)));
    }

    protected encode(writer: WireWriter): string {
        return btoa(writer.toBytes().reduce((text, byte) => text + String.fromCharCode(byte), ""));
    }

    // #endregion
}
