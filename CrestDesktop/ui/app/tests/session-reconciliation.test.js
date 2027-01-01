import assert from "node:assert/strict";
import { after, before, beforeEach, test } from "node:test";
import { fileURLToPath } from "node:url";
import { createServer } from "vite";

const workspaceId = "workspace";
const folderId = "folder";

let server;
let contracts;
let CoreState;
let state;

before(async () => {
    server = await createServer({
        root: fileURLToPath(new URL("../", import.meta.url)),
        server: { middlewareMode: true, watch: null, ws: false },
    });
    contracts = await server.ssrLoadModule("@crest/contracts");
    ({ CoreState } = await server.ssrLoadModule("@crest/core-client"));
});

after(async () => {
    await server?.close();
});

const list = (section, folder, ...ids) => ({
    section,
    folderId: folder,
    rows: ids.map((id) => ({
        id,
        kind: id === folderId ? contracts.SidebarRowKind.folder : contracts.SidebarRowKind.tab,
        parentFolderId: folder,
        depth: folder ? 1 : 0,
        members: id === folderId ? [] : [id],
    })),
    tabCount: ids.length,
});
const space = (id) => ({
    id,
    membership: null,
    folders: [],
    tabs: [],
    history: [],
    sidebar: { lists: [] },
});

beforeEach(() => {
    const { saved, current } = contracts.TabPlacement;
    const first = {
        ...space("A"),
        sidebar: { lists: [list(saved, null, folderId), list(current, null), list(saved, folderId, "one")] },
    };
    state = new CoreState();
    state.apply([
        contracts.WorkspaceOpened({
            workspaceId,
            kind: contracts.WorkspaceKind.persistent,
            session: {
                spaces: [first, space("B"), space("C")],
                defaultSpaceId: "A",
                disposableSeedMarker: null,
                spaceDeletions: [],
                spaceGroups: [],
                appPreferences: null,
            },
        }),
    ]);
});

/** Delivers `change` twice, since every change is idempotent, and checks what the reader holds each time. */
const deliver = (change, check) => {
    for (const delivery of ["first delivery", "repeat"]) {
        state.apply([change]);
        check(delivery);
    }
};

test("a folder keeps one inside as it moves between sections, so a later edit is the one shown", () => {
    const { saved, current } = contracts.TabPlacement;
    // The order of the lists says nothing; each names its section or folder.
    const sorted = (lists) =>
        lists.toSorted((a, b) => (a.folderId ?? a.section.name).localeCompare(b.folderId ?? b.section.name));
    const shows = (expected, lists, removedFolderIds = []) =>
        deliver(contracts.SidebarChanged({ workspaceId, spaceId: "A", lists, removedFolderIds }), (delivery) =>
            assert.deepEqual(sorted(state.space(workspaceId, "A").sidebar.lists), sorted(expected), delivery),
        );

    const savedRoots = [list(saved, null, folderId), list(current, null)];
    const opened = [list(saved, null), list(current, null, folderId), list(current, folderId, "one")];
    shows(opened, opened);

    const returned = [...savedRoots, list(saved, folderId, "one")];
    shows(returned, returned);

    const edited = list(saved, folderId, "one", "two");
    shows([...savedRoots, edited], [edited]);

    const emptied = [list(saved, null), list(current, null)];
    shows(emptied, emptied, [folderId]);
});

test("a retained Space takes its new group and keeps its records as the core orders the Spaces", () => {
    const held = state.space(workspaceId, "A");
    const membership = { primaryId: "B", sharedProfileId: "profile", modifiedAt: new Date(0) };
    const update = { spaceId: "A", membership, profileId: "profile", pinOwnerId: "B" };
    const added = [space("B"), space("D")];
    const order = ["D", "B", "A"];
    const change = contracts.SpacesChanged({ workspaceId, added, removed: ["B", "C"], order, memberships: [update] });
    deliver(change, (delivery) => {
        const workspace = state.workspaces.get(workspaceId);
        assert.deepEqual(workspace.order, order, delivery);
        assert.deepEqual([...workspace.spaces.keys()].toSorted(), order.toSorted(), delivery);
        for (const arrived of added) assert.equal(workspace.spaces.get(arrived.id), arrived, delivery);
        const joined = workspace.spaces.get("A");
        assert.equal(joined.membership, membership, delivery);
        assert.equal(joined.profileId, "profile", delivery);
        assert.equal(joined.pinOwnerId, "B", delivery);
        assert.equal(joined.sidebar, held.sidebar, delivery);
    });
});

test("a Space's records follow each change's own placement, and an order when the change names one", () => {
    const record = (id, title = id) => ({ id, title });
    const holds = (field, change, expected, values) =>
        deliver(change({ workspaceId, spaceId: "A", removed: [], order: null, ...values }), (delivery) =>
            assert.deepEqual(state.space(workspaceId, "A")[field], expected, delivery),
        );
    const [one, two, three, four] = ["1", "2", "3", "4"].map((id) => record(id));

    // An updated tab keeps its place and a new one goes last.
    const { TabsChanged, HistoryChanged } = contracts;
    const renamed = record("1", "renamed");
    holds("tabs", TabsChanged, [one, two, three], { updated: [one, two, three] });
    holds("tabs", TabsChanged, [renamed, three, four], { updated: [renamed, four], removed: ["2"] });
    holds("tabs", TabsChanged, [two, four, renamed, three], { updated: [two], order: ["2", "4", "1", "3"] });

    // Visits go first in their own order, a revisited entry with them.
    const revisited = record("1", "revisited");
    const retitled = record("4", "retitled");
    holds("history", HistoryChanged, [one, two, three], { recorded: [one, two, three] });
    holds("history", HistoryChanged, [four, revisited, two], { recorded: [four, revisited], removed: ["3"] });
    holds("history", HistoryChanged, [revisited, retitled, two], { recorded: [retitled], order: ["1", "4", "2"] });
    holds("history", HistoryChanged, [revisited, record("4", "again"), two], {
        recorded: [record("4", "again")],
        order: ["1", "4", "2"],
    });
});

test("a same-address reload rejects the previous document's audio and artwork", async () => {
    const { PageMediaSessions } = await server.ssrLoadModule("/src/shell/TabStatus/PageMediaSessions.svelte.ts");
    const media = new PageMediaSessions();
    const sent = [];
    const core = { state, request: async () => true, sendQuietly: async (intent) => sent.push(intent) };
    const location = "https://player.test/";
    const commit = (mediaDocument) => {
        const page = { id: "page", workspaceId, live: { url: location }, mediaDocument };
        state.pages.set(page.id, page);
        media.follow(core, workspaceId, [page]);
    };
    const artwork = new Uint8Array([1]);
    const report = {
        pageId: "page",
        document: "old",
        location,
        sequence: 1n,
        active: true,
        playback: contracts.MediaPlayback.Playing,
        audible: true,
        muted: false,
        actions: [],
        artwork,
    };
    commit("old");
    media.mediaSessionChanged(report, core);
    assert.equal(media.artwork("page", "old"), artwork);
    commit("new");
    media.mediaSessionChanged({ ...report, sequence: 2n }, core);
    assert.equal(media.audio("page"), null);
    assert.equal(media.artwork("page", "old"), null);
    media.mediaSessionChanged({ ...report, document: "new" }, core);
    assert.deepEqual(
        sent.map((intent) => intent.document),
        ["old", "new"],
    );
});
