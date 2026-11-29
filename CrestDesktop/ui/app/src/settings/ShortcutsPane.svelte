<script lang="ts" module>
    import type { KeyCombination, ShortcutCommand } from "@crest/contracts";

    /** How a `motion.*` without a transition of its own faded: Motion's 0.3 s on its gentler ease. */
    const fade = { duration: 0.3, ease: [0.25, 0.1, 0.35, 1] } as const;
</script>

<script lang="ts">
    import { AssignShortcut, ShortcutSection, UnassignShortcut } from "@crest/contracts";
    import { CoreRejection } from "@crest/core-client";

    import type { Session } from "../boot";
    import { ShortcutKeys } from "../core/ShortcutKeys";
    import { presence } from "../motion";
    import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
    import { WindowQuestions } from "../shell/questions/WindowQuestions.svelte";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { useCoreVersion } from "../use-core";
    import { ShortcutReassignment } from "./ShortcutReassignment";
    import ShortcutRow from "./ShortcutRow.svelte";
    import { ShortcutsReset } from "./ShortcutsReset";

    /**
     * The Mac's BrowserShortcutSettingsView: a search field and Reset All… over
     * one list of every command by section, each with its keys in a recorder,
     * "Custom" where the person changed them, and a menu that clears them,
     * resets them, and chooses who takes them while a website uses them too.
     * Click a recorder, then press the new keys: Esc cancels, Backspace alone
     * clears. Keys another command holds ask before they move.
     */
    let { session, menus }: { session: Session; menus: CoreMenuPresenter } = $props();

    const shortcuts = $derived((useCoreVersion(session), session.core.state.shortcuts));
    let search = $state("");
    let recording = $state<string | null>(null);
    let warning = $state<string | null>(null);
    const send = (intent: Parameters<typeof session.core.send>[0]) => session.core.send(intent);
    const shown = $derived.by(() => {
        const bindings = shortcuts?.bindings ?? [];
        const query = search.trim().toLowerCase();
        return bindings.filter(
            (binding) =>
                !query ||
                binding.command.title.toLowerCase().includes(query) ||
                (binding.command.searchTerms ?? "").toLowerCase().includes(query) ||
                (binding.keys && new ShortcutKeys(binding.keys).text.toLowerCase().includes(query)),
        );
    });

    const assign = (command: ShortcutCommand, keys: KeyCombination) => {
        recording = null;
        send(AssignShortcut({ command, keys })).catch((error: unknown) => {
            if (!(error instanceof CoreRejection)) throw error;
            const rejection = error.rejection;
            if (rejection.$kind === "ShortcutInUse")
                WindowQuestions.of(session)?.ask(new ShortcutReassignment(session, command, keys, rejection.commands));
            else warning = `${new ShortcutKeys(keys).text} is reserved by Crest.`;
        });
    };
</script>

<div class="shortcuts-editor">
    <div class="shortcuts-controls">
        <span class="settings-search-field">
            <SymbolIcon name="magnifyingglass" size={13} />
            <input bind:value={search} placeholder="Search shortcuts" aria-label="Search shortcuts" />
        </span>
        <button
            type="button"
            class="settings-button"
            disabled={!shortcuts?.isCustomized}
            onclick={() => WindowQuestions.of(session)?.ask(new ShortcutsReset(session))}
        >
            Reset All…
        </button>
    </div>
    {#if warning}
        <p
            class="shortcuts-warning"
            role="alert"
            in:presence={{ pose: { opacity: 0 }, timing: fade }}
            out:presence={{ pose: { opacity: 0 }, timing: fade }}
        >
            <SymbolIcon name="exclamationmark.triangle.fill" size={12} />{warning}
        </p>
    {/if}
    {#if shown.length === 0}<p class="shortcuts-empty">No Results for “{search}”</p>{/if}
    {#each ShortcutSection.all as section (section.name)}
        {@const rows = shown.filter((binding) => binding.command.section === section)}
        {#if rows.length > 0}
            <section class="settings-group">
                <div class="settings-group-header"><h3>{section.title}</h3></div>
                <div class="settings-card">
                    {#each rows as binding (binding.command.name)}
                        <ShortcutRow
                            {menus}
                            {binding}
                            recording={recording === binding.command.name}
                            onRecord={(on) => {
                                warning = null;
                                recording = on ? binding.command.name : null;
                            }}
                            onKeys={(keys) => assign(binding.command, keys)}
                            onClear={() => void send(UnassignShortcut({ command: binding.command })).catch(() => {})}
                            onInvalid={() => (warning = "Use a function key, or a key with Ctrl, Alt, or Shift.")}
                        />
                    {/each}
                </div>
            </section>
        {/if}
    {/each}
    <p class="settings-footer">Click a shortcut, then press the new keys.</p>
</div>
