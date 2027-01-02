import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { fileURLToPath } from "node:url";
import { createServer } from "vite";

const doubles = ["document", "HTMLElement", "HTMLInputElement", "Node"];

let server;
let QuestionSheetModel;
let RecentTabHold;

/** Stands in for an element that can hold the keyboard. */
class Focusable extends EventTarget {
    isConnected = true;
    children = [];

    contains(other) {
        return other === this || this.children.includes(other);
    }

    focus() {
        const from = document.activeElement;
        if (from === this) return;
        document.activeElement = this;
        from?.dispatchEvent(Object.assign(new Event("focusout"), { relatedTarget: this }));
        this.dispatchEvent(new Event("focusin"));
    }
}

before(async () => {
    server = await createServer({
        root: fileURLToPath(new URL("../", import.meta.url)),
        server: { middlewareMode: true, watch: null, ws: false },
    });
    ({ QuestionSheetModel } = await server.ssrLoadModule("/src/shell/questions/QuestionSheetModel.svelte.ts"));
    ({ RecentTabHold } = await server.ssrLoadModule("/src/switcher/RecentTabHold.svelte.ts"));
});

after(async () => {
    for (const name of doubles) delete globalThis[name];
    await server?.close();
});

/** A window whose recent tabs are held, with the key catcher wired as BrowserWindow.svelte wires it. */
function heldWindow() {
    const page = new Focusable();
    for (const name of ["HTMLElement", "Node"]) globalThis[name] = Focusable;
    globalThis.HTMLInputElement = class {};
    globalThis.document = {
        activeElement: null,
        body: new Focusable(),
        querySelector: (selector) => (selector.includes(".page-frame:not") ? page : null),
    };
    const keys = new Focusable();
    const sent = [];
    const hold = Object.create(RecentTabHold.prototype);
    for (const [name, value] of Object.entries({
        keys,
        isKept: true,
        session: { windowId: "window", core: { sendQuietly: (intent) => sent.push(intent) } },
    }))
        Object.defineProperty(hold, name, { value, writable: true });
    keys.addEventListener("focusin", () => hold.gotKeys());
    keys.addEventListener("focusout", () => hold.lostKeys());
    hold.takeKeys();
    return { hold, keys, page, sent };
}

/** Asks a page's question over what has the keyboard, and returns how to answer Stay. */
function ask() {
    const sheet = new Focusable();
    const button = new Focusable();
    sheet.children.push(button);
    const asked = { key: "close", focusTarget: () => button };
    const questions = { presentationKey: {}, current: asked, drew: () => () => {} };
    questions.cancel = () => (questions.current = null);
    const model = new QuestionSheetModel(asked, questions);
    model.hold()(sheet);
    assert.equal(document.activeElement, button);
    model.armsAt = 0;
    return () => model.cancel();
}

test("the keyboard goes to where the held keys are heard", () => {
    const { keys, sent } = heldWindow();
    assert.equal(document.activeElement, keys);
    assert.equal(sent.length, 0);
});

test("a question asked from the recent tabs gives the keyboard back to the page", () => {
    const { hold, page, sent } = heldWindow();
    const stay = ask();
    assert.equal(sent.length, 1, "the question takes the keyboard, which lets the held tabs go");
    hold.isKept = false;
    stay();
    assert.equal(document.activeElement, page);
});
