import assert from "node:assert/strict";
import { test } from "node:test";
import { setImmediate } from "node:timers/promises";
import { fileURLToPath } from "node:url";
import { createServer } from "vite";

test("Settings rechecks consent and discards decisions after the page or profile changes", async (context) => {
    const server = await createServer({
        root: fileURLToPath(new URL("../", import.meta.url)),
        server: { middlewareMode: true, watch: null, ws: false },
    });
    context.after(() => server.close());
    const { WindowSettingsCommits } = await server.ssrLoadModule("/src/settings/WindowSettingsCommits.svelte.ts");
    const { SpaceSettingsCommits } = await server.ssrLoadModule("/src/settings/SpaceSettingsCommits.svelte.ts");
    const { SpaceDownloadFolder } = await server.ssrLoadModule("/src/settings/SpaceDownloadFolder.ts");
    const { WindowQuestions } = await server.ssrLoadModule("/src/shell/questions/WindowQuestions.svelte.ts");
    const {
        ClearPaletteChoices,
        ResetSpacePermissions,
        SettingsDestination,
        SettingsPageContent,
        SettingsConfirmedCommit,
        SettingsImmediateCommit,
        SettingsSpaceTab,
        SettingsSpaceTabContent,
    } = await server.ssrLoadModule("@crest/contracts");

    const spaceId = "space";
    const workspaceId = "workspace";
    const space = { id: spaceId, profileId: "profile", settings: { name: "Home" } };
    const spaces = new Map([[spaceId, space]]);
    const state = { spaces, workspaces: new Map([[workspaceId, { spaces }]]), space: (_, id) => spaces.get(id) };
    const sent = [];
    const intent = ResetSpacePermissions({ spaceId });
    const reset = SettingsConfirmedCommit({
        intent,
        title: "Reset",
        message: "One Space",
        confirmTitle: "Reset",
        isDestructive: true,
    });
    let offered = reset;
    let picker;
    const session = {
        windowId: "window",
        workspaceId,
        state,
        closing: { current: false },
        downloadPreferences: () => [],
        shell: { chooseFolder: () => (picker = Promise.withResolvers()).promise },
        core: {
            state,
            query: async (request) => {
                if (request.destination === SettingsDestination.search) {
                    assert.equal(request.windowId, session.windowId);
                    return { change: offered };
                }
                assert.equal(request.profileId, space.profileId);
                assert.equal(request.spaceId, spaceId);
                return {
                    change:
                        request.tab === SettingsSpaceTab.privacy
                            ? offered
                            : SettingsImmediateCommit({ intent: request.edit }),
                };
            },
            send: async (edit) => sent.push(edit),
        },
    };
    const open = (tab) =>
        new SpaceSettingsCommits(
            session,
            SettingsSpaceTabContent({ tab, spaceId, workspaceId, systemFeatures: [] }),
            () => space,
        );
    const questions = new WindowQuestions(session);
    const privacy = open(SettingsSpaceTab.privacy);
    const ask = async () => {
        await privacy.commit(reset);
        assert.ok(questions.current);
        assert.equal(sent.length, 0);
    };
    await ask();
    offered = { ...reset, message: "Shared group" };
    questions.confirm(questions.current);
    await setImmediate();
    assert.equal(sent.length, 0);
    await ask();
    questions.confirm(questions.current);
    await setImmediate();
    assert.deepEqual(sent.splice(0), [intent]);
    await ask();
    privacy.retire();
    assert.equal(questions.current, null);

    const search = WindowSettingsCommits.forPage(
        session,
        SettingsPageContent({
            destination: SettingsDestination.search,
            workspaceId,
            windowId: session.windowId,
            systemFeatures: [],
        }),
    );
    const clear = SettingsConfirmedCommit({ ...reset, intent: ClearPaletteChoices() });
    offered = clear;
    await search.commit(clear);
    assert.ok(questions.current);
    offered = null;
    questions.confirm(questions.current);
    await setImmediate();
    assert.equal(sent.length, 0);

    offered = clear;
    await search.commit(clear);
    assert.ok(questions.current);
    questions.confirm(questions.current);
    search.retire();
    await setImmediate();
    assert.equal(sent.length, 0);

    for (const update of [{ isLocked: true }, { isDeleting: true }, { profileId: "other" }, null]) {
        const browsing = open(SettingsSpaceTab.browsing);
        SpaceDownloadFolder.inWindow(browsing).choose();
        if (update) spaces.set(spaceId, { ...space, ...update });
        else browsing.retire();
        picker.resolve("/local/folder");
        await setImmediate();
        assert.equal(sent.length, 0);
        spaces.set(spaceId, space);
    }
    SpaceDownloadFolder.inWindow(open(SettingsSpaceTab.browsing)).choose();
    picker.resolve("/local/folder");
    await setImmediate();
    assert.equal(sent[0].folder.name, "folder");
});
