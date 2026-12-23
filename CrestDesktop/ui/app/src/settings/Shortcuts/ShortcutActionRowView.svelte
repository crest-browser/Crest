<script lang="ts">
    import { SettingsLabel, SymbolMenuIcon } from "@crest/contracts";

    import { ShortcutKeys } from "../../core/ShortcutKeys";
    import MenuIconView from "../../shell/ContextMenu/MenuIconView.svelte";
    import MenuItemRow from "../../shell/ContextMenu/MenuItemRow.svelte";
    import type { MenuPanel } from "../../shell/ContextMenu/MenuPanel.svelte";
    import type { ShortcutAction } from "./ShortcutActionLine";

    /** One item of a shortcut row's menu: the check on one that is on, its icon, its title, and the keys it changes. */
    let { action, panel, index }: { action: ShortcutAction; panel: MenuPanel; index: number } = $props();

    const keys = $derived(ShortcutKeys.menuText(action.keys ?? null) ?? SettingsLabel.noKeys.text);
</script>

<MenuItemRow
    {panel}
    {index}
    enabled={action.isEnabled ?? true}
    checkable={action.isOn !== undefined}
    exclusive={action.isExclusive}
    checked={action.isOn}
>
    <MenuIconView icon={SymbolMenuIcon({ symbol: action.symbol })} />
    <span class="context-menu-title">{action.title}</span>
    {#if action.showsKeys}<span class="context-menu-keys">{keys}</span>{/if}
</MenuItemRow>
