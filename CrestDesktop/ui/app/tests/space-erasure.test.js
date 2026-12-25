import assert from "node:assert/strict";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { createServer } from "vite";

test("a window reports only its own unfinished group deletions after other windows start erasure", async (context) => {
    const server = await createServer({
        root: fileURLToPath(new URL("../", import.meta.url)),
        server: { middlewareMode: true, watch: null, ws: false },
    });
    context.after(() => server.close());
    const { SpaceErasure } = await server.ssrLoadModule("/src/spaces/SpaceErasure.ts");
    const { BeginDeletingSpaceGroup, SpaceDeletionBegan, WorkspaceChanged } =
        await server.ssrLoadModule("@crest/contracts");
    const workspaceId = "workspace";
    const windowId = "current";
    const spaceId = "group";
    const group = BeginDeletingSpaceGroup({ workspaceId, windowId, spaceId });
    for (const childFails of [false, true]) {
        const deletions = ["unrelated", "child", spaceId].map((id) => ({ id, spaceId: id, erasing: [] }));
        const spaces = new Map(deletions.map((entry) => [entry.id, { settings: { name: entry.id }, tabs: [] }]));
        const workspace = { spaceDeletions: [], spaces, kind: { isPrivate: false } };
        const session = {
            workspaceId,
            windowId,
            core: {
                state: { workspaces: new Map([[workspaceId, workspace]]), pages: new Map() },
                async query() {
                    return workspace.spaceDeletions.map((deletion) => ({ deletion, ready: true }));
                },
                async send(intent) {
                    if (intent === group) {
                        workspace.spaceDeletions = deletions;
                        return [
                            WorkspaceChanged({ workspaceId, spaceDeletions: deletions }),
                            SpaceDeletionBegan({
                                workspaceId,
                                windowId: "other",
                                spaceId: "unrelated",
                                operationIds: ["unrelated"],
                            }),
                            SpaceDeletionBegan({ workspaceId, windowId, spaceId, operationIds: ["child", spaceId] }),
                        ];
                    }
                    if (intent.spaceId === "unrelated" || (childFails && intent.spaceId === "child"))
                        throw new Error("Disk unavailable.");
                    workspace.spaceDeletions = workspace.spaceDeletions.filter(
                        (entry) => entry.id !== intent.operationId,
                    );
                    spaces.delete(intent.spaceId);
                    return [];
                },
            },
        };
        const result = new SpaceErasure(session).finishAfter(group, spaceId);
        if (childFails) {
            await assert.rejects(result, (error) => {
                assert.match(error.message, /primary Space was removed/i);
                assert.match(error.message, /child/);
                assert.doesNotMatch(error.message, /unrelated/);
                return true;
            });
        } else await result;
        assert.equal(spaces.has(spaceId), false);
        assert.equal(spaces.has("unrelated"), true);
    }
});
