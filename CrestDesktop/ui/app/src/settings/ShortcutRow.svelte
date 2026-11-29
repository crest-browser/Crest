<script lang="ts">
    import { untrack } from "svelte";

    import { type KeyCombination, type ShortcutBinding, ShortcutModifiers, ShortcutRowMenu } from "@crest/contracts";

    import { KeyboardKey } from "../core/KeyboardKey";
    import { KeyCapture } from "../core/KeyCapture.svelte";
    import { ShortcutKeys } from "../core/ShortcutKeys";
    import { SpecialKey } from "../core/SpecialKey";
    import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
    import SymbolIcon from "../SymbolIcon.svelte";

    let {
        menus,
        binding,
        recording,
        onRecord,
        onKeys,
        onClear,
        onInvalid,
    }: {
        /** The window's menus, which the row's own, the core's `ShortcutRowMenu`, opens on. */
        menus: CoreMenuPresenter;
        binding: ShortcutBinding;
        recording: boolean;
        onRecord: (on: boolean) => void;
        onKeys: (keys: KeyCombination) => void;
        onClear: () => void;
        onInvalid: () => void;
    } = $props();

    const command = $derived(binding.command);
    let recorder: HTMLButtonElement | undefined;
    // While it records, the window binds no keys, so every key reaches it.
    $effect(() => {
        if (!recording) return;
        return untrack(() => {
            recorder?.focus();
            return KeyCapture.shared.begin();
        });
    });
</script>

<!-- svelte-ignore a11y_no_static_element_interactions -->
<div class="settings-row shortcut-row" oncontextmenu={(event) => menus.openAt(event, ShortcutRowMenu({ command }))}>
    <span class="settings-row-title shortcut-title">{command.title}</span>
    {#if binding.isCustomized}<span class="shortcut-custom">Custom</span>{/if}
    <button
        bind:this={recorder}
        type="button"
        class={["shortcut-recorder", recording && "recording"]}
        title="Click, then press the new shortcut"
        aria-label={`${command.title} shortcut`}
        onclick={() => onRecord(!recording)}
        onfocusout={() => recording && onRecord(false)}
        onkeydown={(event) => {
            if (!recording) return;
            event.preventDefault();
            event.stopPropagation();
            const plain = !event.ctrlKey && !event.altKey && !event.shiftKey && !event.metaKey;
            if (plain && KeyboardKey.escape.matches(event)) return onRecord(false);
            if (plain && (KeyboardKey.backspace.matches(event) || KeyboardKey.delete.matches(event))) {
                onRecord(false);
                return onClear();
            }
            const keys = ShortcutKeys.pressed(event);
            if (!keys) return;
            // Keys holding the Windows key are the system's, which a window never binds.
            if (keys.modifiers & ShortcutModifiers.Control) return onInvalid();
            const function_ = keys.isSpecialKey && (SpecialKey.named(keys.key)?.key.functionKeyNumber ?? null) !== null;
            const held =
                keys.modifiers &
                (ShortcutModifiers.Command |
                    ShortcutModifiers.Option |
                    ShortcutModifiers.Shift |
                    ShortcutModifiers.Control);
            if (!function_ && !held) return onInvalid();
            onKeys(keys);
        }}
    >
        {recording ? "Type Shortcut" : binding.keys ? new ShortcutKeys(binding.keys).text : "—"}
    </button>
    <button
        type="button"
        class="shortcut-actions"
        aria-label="Shortcut Actions"
        title="Shortcut Actions"
        onclick={(event) => menus.openBelow(event.currentTarget, ShortcutRowMenu({ command }))}
    >
        <SymbolIcon name="ellipsis" size={14} />
    </button>
</div>
