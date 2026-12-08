import assert from "node:assert/strict";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { createServer } from "vite";

test("alternate zoom chords follow effective bindings and yield to assigned keys", async (context) => {
    const server = await createServer({
        root: fileURLToPath(new URL("../", import.meta.url)),
        server: { middlewareMode: true, watch: null, ws: false },
    });
    context.after(() => server.close());
    const { WindowShortcuts } = await server.ssrLoadModule("/src/shell/WindowShortcuts.svelte.ts");
    const { ShortcutCommand, ShortcutModifiers, ShortcutPreference } = await server.ssrLoadModule("@crest/contracts");
    const binding = (command, key, modifiers = ShortcutModifiers.Command) => ({
        command,
        keys: key === null ? null : { key, isSpecialKey: false, modifiers },
        preference: ShortcutPreference.preferWebsite,
        yieldsToTextEditing: false,
    });
    const defaultZoom = binding(ShortcutCommand.zoomIn, "=");
    const reassignedPlus = binding(ShortcutCommand.zoomOut, "=", ShortcutModifiers.Command | ShortcutModifiers.Shift);
    const plus = (bindings, unavailable) =>
        WindowShortcuts.commandBindings(bindings, unavailable).find(
            (chord) => chord.key === 0xbb && chord.control && chord.shift && !chord.alt,
        );

    assert.equal(plus([defaultZoom])?.command, ShortcutCommand.zoomIn.name);
    assert.equal(plus([defaultZoom, reassignedPlus])?.command, ShortcutCommand.zoomOut.name);
    assert.equal(plus([defaultZoom, reassignedPlus], [ShortcutCommand.zoomOut]), undefined);
    assert.equal(plus([binding(ShortcutCommand.zoomIn, "j")]), undefined);
    assert.equal(plus([binding(ShortcutCommand.zoomIn, null)]), undefined);

    for (const [command, key, keypad] of [
        [ShortcutCommand.zoomIn, "=", 0x6b],
        [ShortcutCommand.zoomOut, "-", 0x6d],
        [ShortcutCommand.actualSize, "0", 0x60],
    ]) {
        const chord = { ...binding(command, key), preference: ShortcutPreference.preferCrest };
        const findKeypad = (bindings, unavailable) =>
            WindowShortcuts.commandBindings(bindings, unavailable).find((entry) => entry.key === keypad);

        const alternate = findKeypad([chord]);
        assert.equal(alternate?.command, command.name);
        assert.equal(alternate?.control, true);
        assert.equal(alternate?.shift, false);
        assert.equal(alternate?.beforePage, true);
        assert.equal(findKeypad([chord], [command]), undefined);
        assert.equal(findKeypad([binding(command, null)]), undefined);
        assert.equal(findKeypad([binding(command, "j")]), undefined);
    }
});
