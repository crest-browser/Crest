import assert from "node:assert/strict";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { createServer } from "vite";

test("Library windows and keyboard moves reach across date sections when tiles reflow", async (context) => {
    const server = await createServer({
        root: fileURLToPath(new URL("../", import.meta.url)),
        server: { middlewareMode: true, watch: null, ws: false },
    });
    context.after(() => server.close());
    const { LibraryTimelineLayout } = await server.ssrLoadModule("/src/utilities/Library/LibraryTimelineLayout.ts");
    const recent = ["download", "visit-one", "archived", "visit-two", "visit-three"];
    const older = Array.from({ length: 200 }, (_, index) => `older-${index}`);
    const sections = [
        { id: "recent", rows: recent.map((id) => ({ id })) },
        { id: "older", rows: older.map((id) => ({ id })) },
    ];

    for (const columns of [1, 2, 3]) {
        const timeline = new LibraryTimelineLayout(
            sections,
            {
                columns: Array.from({ length: columns }, (_, index) => ({ offset: index * 110, width: 110 })),
                rowGap: 10,
                topPadding: 4,
                bottomPadding: 4,
            },
            (id) => (id === "recent" ? 48 : 65),
            (id) => (id === "download" ? 135 : 115),
        );

        const reached = new Set();
        for (let offset = 0; offset < timeline.height; offset += 380) {
            for (const item of timeline.visible(offset, offset + 380)) reached.add(item.row.id);
        }
        assert.deepEqual([...reached], [...recent, ...older]);
        assert.equal(timeline.nextLine(timeline.item("visit-three"), 1)?.row.id, older[(recent.length - 1) % columns]);
        assert.equal(timeline.page(timeline.item("older-199"), -timeline.height).section.section.id, "recent");
        assert.equal(timeline.firstAt(timeline.height)?.row.id, "older-199");
    }
});
