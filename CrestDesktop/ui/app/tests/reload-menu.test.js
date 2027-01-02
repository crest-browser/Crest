import assert from "node:assert/strict";
import { test } from "node:test";
import { setImmediate } from "node:timers/promises";
import { fileURLToPath } from "node:url";
import { createServer } from "vite";

test("clearing from Reload stays on the shown tab under a Peek and refuses stale choices", async (context) => {
    const server = await createServer({
        root: fileURLToPath(new URL("../", import.meta.url)),
        server: { middlewareMode: true, watch: null, ws: false },
    });
    context.after(() => server.close());
    const { render } = await server.ssrLoadModule("svelte/server");
    const { LayoutPieces } = await server.ssrLoadModule("/src/shell/Layout/LayoutPieces.svelte.ts");
    const { PageReloadModel } = await server.ssrLoadModule("/src/shell/Sidebar/PageReloadModel.svelte.ts");
    const { BrowserCommand, MenuCommandChoice, MenuActionRow } = await server.ssrLoadModule("@crest/contracts");
    const page = { id: "tab", live: { url: "https://shown.example/" } };
    const projection = { page };
    const commands = { context: { current: () => ({ pageId: "peek" }), forPage: (pageId) => ({ pageId }) } };
    const choice = MenuCommandChoice({ command: BrowserCommand.clearSiteCookies });
    const sent = [];
    const core = {
        async query(question) {
            assert.equal(question.context.pageId, page.id);
            return { rows: [MenuActionRow({ choice, isEnabled: true })] };
        },
        async send(intent) {
            sent.push(intent);
            return [];
        },
    };
    const presented = [];
    const menus = { layer: { present: (_point, rows) => presented.push(...rows) } };
    globalThis.Element = class {};
    context.after(() => delete globalThis.Element);
    await render(() => {
        const { navigation } = new LayoutPieces({
            session: { core },
            projection,
            commands,
            menus,
            browsing: { hides: () => false },
        });
        navigation.openMenu(new PageReloadModel(navigation), {
            currentTarget: { isConnected: true },
            preventDefault() {},
            stopPropagation() {},
        });
    });
    await setImmediate();
    assert.equal(presented.length, 1);
    const [clear] = presented;
    clear.perform();
    assert.equal(sent.length, 1);
    assert.equal(sent[0].context.pageId, page.id);
    assert.equal(sent[0].choice, choice);
    projection.page = { ...page, live: { url: "https://other.example/" } };
    clear.perform();
    projection.page = { ...page, id: "other" };
    clear.perform();
    assert.equal(sent.length, 1);
});
