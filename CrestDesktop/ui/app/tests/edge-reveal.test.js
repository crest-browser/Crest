import assert from "node:assert/strict";
import { after, before, beforeEach, test } from "node:test";
import { fileURLToPath } from "node:url";
import { createServer } from "vite";

let server;
let modules;
let frames;
let shell;
let reveal;
let stop;

before(async () => {
    server = await createServer({
        root: fileURLToPath(new URL("../", import.meta.url)),
        server: { middlewareMode: true, watch: null, ws: false },
    });
    const { LayoutEdge } = await server.ssrLoadModule("@crest/contracts");
    const { EdgeReveal } = await server.ssrLoadModule("/src/shell/Layout/EdgeReveal.svelte.ts");
    modules = { LayoutEdge, EdgeReveal };
});

after(async () => {
    delete globalThis.window;
    delete globalThis.document;
    delete globalThis.innerWidth;
    delete globalThis.innerHeight;
    delete globalThis.requestAnimationFrame;
    delete globalThis.cancelAnimationFrame;
    await server?.close();
});

/** Starts a title bar 52 tall that hides, in a window 1000 by 800, with the pointer in the page. */
beforeEach((context) => {
    context.mock.timers.enable({ apis: ["setTimeout"] });
    frames = [];
    globalThis.window = new EventTarget();
    globalThis.document = { documentElement: new EventTarget(), elementFromPoint: () => null };
    globalThis.innerWidth = 1000;
    globalThis.innerHeight = 800;
    globalThis.requestAnimationFrame = (frame) => frames.push(frame);
    globalThis.cancelAnimationFrame = () => {};
    shell = {
        frame: { active: true },
        trackCaptionPointer: () => Promise.resolve(),
        subscribeFrame: (report) => {
            shell.report = report;
            return () => {};
        },
    };
    reveal = new modules.EdgeReveal({
        shell,
        appearance: { current: { sidebarRevealWidth: 14, sidebarRevealDelay: 100 } },
        edge: modules.LayoutEdge.top,
        hides: true,
        isNeeded: false,
        showsMenu: false,
    });
    reveal.element = { offsetHeight: 52, offsetWidth: 1000, contains: () => false };
    stop?.();
    stop = reveal.follow();
    move(500, 400);
});

const passFrame = () => frames.splice(0).forEach((frame) => frame());
const at = (type, x, y) => Object.assign(new Event(type), { clientX: x, clientY: y });
const move = (x, y) => window.dispatchEvent(at("pointermove", x, y));
const leave = (x, y) => document.documentElement.dispatchEvent(at("mouseleave", x, y));
const caption = (y) => {
    shell.frame = { active: true, captionHovered: true, captionPointerFractionY: y / innerHeight };
    shell.report();
};
const captionEnds = () => {
    shell.frame = { active: true, captionHovered: false };
    shell.report();
};
const wait = (context, time) => {
    passFrame();
    context.mock.timers.tick(time);
    passFrame();
};
const bringOut = (context) => {
    caption(2);
    wait(context, 100);
    assert.equal(reveal.isConcealed, false);
};

test("a page's move that arrives after the caption's report doesn't stop the title bar coming out", (context) => {
    caption(2);
    move(500, 120);
    leave(500, 120);
    wait(context, 100);
    assert.equal(reveal.isConcealed, false);
    move(500, 200);
    wait(context, 0);
    assert.equal(reveal.isConcealed, false);
});

test("a pointer that only passes the top edge doesn't bring the title bar out", (context) => {
    caption(2);
    move(500, 200);
    captionEnds();
    wait(context, 200);
    assert.equal(reveal.isConcealed, true);
});

test("the title bar goes away once the pointer is back on the page, and stays for one on its buttons", (context) => {
    bringOut(context);
    move(500, 30);
    captionEnds();
    wait(context, 0);
    assert.equal(reveal.isConcealed, false);
    leave(500, 20);
    wait(context, 0);
    assert.equal(reveal.isConcealed, false, "Windows takes the pointer before it reports the caption");
    caption(20);
    move(500, 400);
    captionEnds();
    wait(context, 0);
    assert.equal(reveal.isConcealed, true);
});

test("the title bar goes away when the pointer leaves through a side", (context) => {
    bringOut(context);
    move(3, 30);
    captionEnds();
    leave(-6, 30);
    wait(context, 0);
    assert.equal(reveal.isConcealed, true);
});

test("a leave that arrives after the caption's report doesn't hold the title bar out", (context) => {
    for (const events of [
        () => [leave(990, 20), captionEnds()],
        () => [captionEnds(), leave(990, 20)],
        () => [leave(1006, 20), captionEnds()],
    ]) {
        bringOut(context);
        caption(20);
        events();
        wait(context, 0);
        assert.equal(reveal.isConcealed, true);
        move(500, 400);
    }
});

test("a pointer that leaves through a side beside the top edge doesn't bring the title bar out", (context) => {
    move(3, 10);
    reveal.reach();
    leave(-6, 10);
    wait(context, 200);
    assert.equal(reveal.isConcealed, true);
});
