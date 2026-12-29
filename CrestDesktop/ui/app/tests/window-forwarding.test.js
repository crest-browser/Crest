import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { fileURLToPath } from "node:url";
import { createServer } from "vite";

let server;
let WindowForwarding;
let WindowBroughtForward;

before(async () => {
    server = await createServer({
        root: fileURLToPath(new URL("../", import.meta.url)),
        server: { middlewareMode: true, watch: null, ws: false },
    });
    ({ WindowForwarding } = await server.ssrLoadModule("/src/shell/WindowForwarding.ts"));
    ({ WindowBroughtForward } = await server.ssrLoadModule("@crest/contracts"));
});

after(() => server?.close());

/** A Quick Window's frame `frame-1` beside the browser window `window-1`, which counts how often it comes forward. */
function quickWindow(active) {
    const frames = new Set();
    const shell = {
        frame: { active },
        raised: 0,
        focusWindow: async () => ((shell.raised += 1), true),
        subscribeFrame: (listener) => (frames.add(listener), () => frames.delete(listener)),
        turn(isActive) {
            shell.frame = { active: isActive };
            for (const listener of frames) listener();
        },
    };
    let tell = () => undefined;
    const state = {
        subscribe(listener) {
            tell = listener;
            return () => (tell = () => undefined);
        },
    };
    const session = { shell, shellWindowId: "frame-1", windowId: "window-1", core: { state } };
    return { shell, session, bring: (windowId) => tell([WindowBroughtForward({ windowId })]) };
}

test("a Quick Window comes forward for its own frame, not for the window beside it", () => {
    const { shell, session, bring } = quickWindow(false);
    const stop = WindowForwarding.follow(session);
    bring("window-1");
    assert.equal(shell.raised, 0);
    bring("frame-1");
    assert.equal(shell.raised, 1);
    stop();
    bring("frame-1");
    assert.equal(shell.raised, 1);
});

test("a window already in front stays as it is", () => {
    const { shell, session, bring } = quickWindow(true);
    WindowForwarding.follow(session);
    bring("frame-1");
    assert.equal(shell.raised, 0);
});

test("a window that loses the front as it comes forward returns, and later leaves it to the person", async (context) => {
    context.mock.timers.enable({ apis: ["setTimeout"] });
    let now = 0;
    context.mock.method(performance, "now", () => now);
    const { shell, session, bring } = quickWindow(false);
    const stop = WindowForwarding.follow(session);
    bring("frame-1");
    shell.turn(false);
    context.mock.timers.tick(100);
    assert.equal(shell.raised, 1);
    shell.turn(true);
    shell.turn(false);
    context.mock.timers.tick(100);
    assert.equal(shell.raised, 2);
    shell.turn(true);
    now = 1000;
    shell.turn(false);
    context.mock.timers.tick(100);
    assert.equal(shell.raised, 2);
    now = 2000;
    bring("frame-1");
    shell.turn(true);
    shell.turn(false);
    stop();
    context.mock.timers.tick(100);
    assert.equal(shell.raised, 3);
});
