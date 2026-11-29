<script lang="ts">
    import { Select } from "bits-ui";

    import { entranceScale, motion as tokens } from "@crest/design";

    import { presence } from "../../motion";
    import MenuIconView from "../../shell/ContextMenu/MenuIconView.svelte";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { SettingsMenuChoice } from "../SettingsMenuChoice";

    /**
     * A row's menu of options, as the Mac's pop-up button shows one: the
     * chosen option, with its icon where it has one, at the row's trailing
     * edge, and a menu on the window's flyout listing every option, the chosen
     * one checked. It always shows the option the core has chosen.
     */
    let {
        id,
        label,
        menu,
        disabled = false,
    }: {
        /** The trigger's id, which the row's title labels. */
        id: string;
        label: string;
        menu: SettingsMenuChoice;
        disabled?: boolean;
    } = $props();
</script>

<Select.Root type="single" {disabled} bind:value={() => menu.value, (value) => menu.choose(value)}>
    <span class="settings-select">
        <Select.Trigger {id} class="settings-select-trigger" aria-label={label}>
            {#if menu.selected?.icon}<MenuIconView icon={menu.selected.icon} />{/if}
            <span class="settings-select-title">{menu.selected?.title ?? ""}</span>
        </Select.Trigger>
        <SymbolIcon name="chevron.up.chevron.down" size={11} class="settings-select-glyph" />
    </span>
    <Select.Portal to=".browser-window">
        <Select.Content class="context-menu settings-select-menu" side="bottom" align="end" sideOffset={4} forceMount>
            {#snippet child({ wrapperProps, props, open })}
                {#if open}
                    <div {...wrapperProps} class="settings-select-layer">
                        <div
                            {...props}
                            in:presence={{ pose: { opacity: 0, scale: entranceScale }, timing: tokens.floatingPane }}
                        >
                            {#each menu.entries as entry (entry.value)}
                                <Select.Item class="context-menu-item" value={entry.value} label={entry.option.title}>
                                    {#snippet children({ selected })}
                                        <span class="context-menu-check" aria-hidden="true">
                                            {#if selected}<SymbolIcon
                                                    name="checkmark"
                                                    size={12}
                                                    strokeWidth={2.25}
                                                />{/if}
                                        </span>
                                        {#if entry.option.icon}<MenuIconView icon={entry.option.icon} />{/if}
                                        <span class="context-menu-title">{entry.option.title}</span>
                                    {/snippet}
                                </Select.Item>
                            {/each}
                        </div>
                    </div>
                {/if}
            {/snippet}
        </Select.Content>
    </Select.Portal>
</Select.Root>
