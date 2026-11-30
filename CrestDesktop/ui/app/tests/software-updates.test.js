import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { fileURLToPath } from "node:url";
import { createServer } from "vite";

let server;
let Appcast;
let SoftwareUpdates;
let CoreRejection;
let SetupBusy;
let UpdateChannel;
let UpdateCommand;
let UpdateStep;

before(async () => {
    server = await createServer({
        root: fileURLToPath(new URL("../", import.meta.url)),
        server: { middlewareMode: true, watch: null, ws: false },
    });
    ({ Appcast } = await server.ssrLoadModule("/src/updates/Appcast.ts"));
    ({ SoftwareUpdates } = await server.ssrLoadModule("/src/updates/SoftwareUpdates.svelte.ts"));
    ({ CoreRejection } = await server.ssrLoadModule("@crest/core-client"));
    ({ SetupBusy, UpdateChannel, UpdateCommand, UpdateStep } = await server.ssrLoadModule("@crest/contracts"));
});

after(async () => {
    await server?.close();
});

class ParsedFeed {
    // #region Variables

    /** The document's item, exposed as a DOM element. */
    item;
    /** The document has no active document type. */
    doctype = null;

    // #endregion

    // #region Constructors

    /** One Windows enclosure and the fields the feed lists alongside it. */
    constructor(shortVersion, title) {
        this.item = {
            getElementsByTagName(name) {
                if (name === "title") return [{ textContent: title }];
                assert.equal(name, "enclosure");
                return [
                    {
                        getAttribute: (attribute) =>
                            ({ url: "https://updates.invalid/setup.exe", length: "1024" })[attribute],
                        getAttributeNS: (_namespace, attribute) => ({ os: "windows", edSignature: "AAAA" })[attribute],
                    },
                ];
            },
            getElementsByTagNameNS(_namespace, name) {
                if (name === "version") return [{ textContent: "2100" }];
                if (name === "shortVersionString" && shortVersion !== null) return [{ textContent: shortVersion }];
                return [];
            },
        };
    }

    // #endregion

    // #region Actions - DOM

    /** The document's RSS root or item. */
    getElementsByTagName(name) {
        if (name === "rss") return [{}];
        if (name === "item") return { item: (index) => (index === 0 ? this.item : null) };
        assert.equal(name, "parsererror");
        return [];
    }

    // #endregion
}

function stubParser(context, parse) {
    const previous = Object.getOwnPropertyDescriptor(globalThis, "DOMParser");
    Object.defineProperty(globalThis, "DOMParser", {
        configurable: true,
        value: class {
            parseFromString = parse;
        },
    });
    context.after(() => {
        if (previous) Object.defineProperty(globalThis, "DOMParser", previous);
        else delete globalThis.DOMParser;
    });
}

class UpdateSession {
    // #region Variables

    /** The interface under test. */
    updates = new SoftwareUpdates();
    /** The feed offered by the shell on the next check. */
    feed = "<rss/>";
    /** The reply read by the next updater query. */
    answer = { followed: UpdateChannel.development, offered: [UpdateChannel.development], forgetsSaved: false };
    /** The error thrown by the next updater query, if any. */
    queryError = null;
    /** The number of install requests received by the shell. */
    installs = 0;

    // #endregion

    // #region Actions - Updates

    /** Connects the updater to the shell and core stand-ins and obtains an offer. */
    async offer(context) {
        stubParser(context, () => new ParsedFeed("2.1", "Crest"));
        await this.updates.start(this, this, false);
        this.answer = { index: 0 };
        assert.equal(await this.updates.check(), true);
        assert.equal(this.updates.phase.step, UpdateStep.available);
    }

    /** Reports an installed build. */
    async updateSettings() {
        return { build: 2000, version: "2.0", channel: UpdateChannel.development.name };
    }

    /** Answers the feed request, including an unavailable feed when null. */
    async updateFeed() {
        return this.feed;
    }

    /** Counts the requests the updater hands to the shell. */
    async installUpdate() {
        this.installs += 1;
        return { result: "installing" };
    }

    /** Gives the updater the prepared core reply or throws the prepared error. */
    async query() {
        if (this.queryError) throw this.queryError;
        return this.answer;
    }

    // #endregion
}

test("withdraws an offer only after a successful scheduled check finds no candidate", async (context) => {
    const session = new UpdateSession();
    await session.offer(context);
    session.feed = null;
    assert.equal(await session.updates.check(true), true);
    assert.equal(session.updates.phase.step, UpdateStep.available);

    session.feed = "<rss/>";
    session.answer = { index: null };
    assert.equal(await session.updates.check(true), true);
    assert.equal(session.updates.phase.step, UpdateStep.upToDate);
    assert.equal(session.updates.phase.step.offers.includes(UpdateCommand.install), false);
    await session.updates.install();
    assert.equal(session.installs, 0);

    session.feed = null;
    assert.equal(await session.updates.check(true), true);
    assert.equal(session.updates.phase.step, UpdateStep.upToDate);
});

test("refuses declaration markers inside comment text before calling the XML parser", (context) => {
    const parse = context.mock.fn(() => new ParsedFeed("2.1", "Crest"));
    stubParser(context, parse);
    assert.equal(Appcast.releasesIn("<rss><!-- <![CDATA[ <!dOcTyPe example> ]]> --></rss>"), null);
    assert.equal(Appcast.releasesIn("<rss><!-- <![CDATA[ <!eNtItY example> ]]> --></rss>"), null);
    assert.equal(parse.mock.callCount(), 0);
});

test("declines an item whose lower-looking title stands in for a missing short version", (context) => {
    stubParser(context, () => new ParsedFeed(null, "1.9"));
    assert.deepEqual(Appcast.releasesIn("<rss/>"), []);
});

test("lets a check run again after the core refuses the install's version query", async (context) => {
    const session = new UpdateSession();
    await session.offer(context);
    session.queryError = new CoreRejection(SetupBusy());
    await session.updates.install();
    assert.equal(session.updates.phase.step, UpdateStep.failed);
    assert.equal(session.installs, 0);
    session.queryError = null;
    assert.equal(await session.updates.check(), true);
    assert.equal(session.updates.phase.step, UpdateStep.available);

    session.queryError = new Error("unexpected query failure");
    await assert.rejects(session.updates.install(), session.queryError);
    assert.equal(session.installs, 0);
});
