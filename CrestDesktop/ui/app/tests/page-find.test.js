import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { fileURLToPath } from "node:url";
import { createServer } from "vite";

let server;
let WindowFindPages;
let FindBarStatus;
let PageNavigationStarted;
let PageNavigationCommitted;

before(async () => {
    server = await createServer({
        root: fileURLToPath(new URL("../", import.meta.url)),
        server: { middlewareMode: true, watch: null, ws: false },
    });
    ({ WindowFindPages } = await server.ssrLoadModule("/src/shell/WindowFindPages.svelte.ts"));
    ({ FindBarStatus, PageNavigationStarted, PageNavigationCommitted } =
        await server.ssrLoadModule("@crest/contracts"));
});

after(async () => {
    await server?.close();
});

test("navigation clears only its page and retires searches waiting on the native clear", async () => {
    const requests = [];
    const clearing = Promise.withResolvers();
    const workspaceId = "workspace";
    const windowId = "current";
    const live = { url: "https://example.test", pendingUrl: null };
    const page = { workspaceId, windowId, live, phase: { holdsEnginePage: true } };
    const core = {
        state: {
            pages: new Map([
                ["navigating", page],
                ["another", page],
            ]),
        },
        request(request) {
            requests.push([request.pageId, request.query]);
            return request.query ? Promise.resolve(true) : clearing.promise;
        },
        async query({ matches, activeMatch }) {
            return { status: FindBarStatus.found, count: { total: matches, ordinal: activeMatch } };
        },
    };
    const window = new WindowFindPages({ core, workspaceId, windowId, shell: {} });
    window.present("navigating");
    window.present("another");
    const navigating = window.read("navigating");
    const another = window.read("another");
    navigating.search("old");
    another.search("other");
    window.finished({ pageId: "another", matches: 2, activeMatch: 1 });

    window.presented(PageNavigationStarted({ pageId: "navigating" }));
    assert.equal(navigating.presented, false);
    assert.equal(another.presented, true);
    window.present("navigating");
    navigating.search("outgoing");
    window.presented(PageNavigationCommitted({ pageId: "navigating", url: live.url, isLoading: true }));
    window.present("navigating");
    navigating.search("fresh");
    window.finished({ pageId: "navigating", matches: 0, activeMatch: 0 });

    assert.deepEqual(requests, [
        ["navigating", "old"],
        ["another", "other"],
        ["navigating", ""],
    ]);
    assert.equal(navigating.reading.status, FindBarStatus.searching);
    clearing.resolve(true);
    await new Promise((resolve) => setImmediate(resolve));
    assert.deepEqual(requests.at(-1), ["navigating", "fresh"]);
    assert.equal(requests.length, 4);

    window.finished({ pageId: "navigating", matches: 3, activeMatch: 1 });
    await new Promise((resolve) => setImmediate(resolve));
    assert.deepEqual(navigating.reading.count, { total: 3, ordinal: 1 });
    assert.deepEqual(another.reading.count, { total: 2, ordinal: 1 });

    core.state.pages.set("navigating", { ...page, windowId: "destination" });
    window.presented(PageNavigationStarted({ pageId: "navigating" }));
    assert.equal(navigating.presented, false);
    assert.equal(requests.length, 4);
});
