<script lang="ts">
    import SymbolIcon from "../../SymbolIcon.svelte";
    import MenuIconView from "./MenuIconView.svelte";
    import MenuItemRow from "./MenuItemRow.svelte";
    import type { MenuPanel } from "./MenuPanel.svelte";
    import type { SubmenuRowFace } from "./MenuRowFaces";

    /** A row that opens a submenu beside it, such as Move to Space, with the chevron at its end. */
    let { row, panel, index }: { row: SubmenuRowFace; panel: MenuPanel; index: number } = $props();
</script>

<MenuItemRow {panel} {index} enabled={row.isEnabled} opensSubmenu>
    <MenuIconView icon={row.icon} />
    <span class="context-menu-title">{row.title}</span>
    <span class="context-menu-chevron" aria-hidden="true">
        <SymbolIcon name="chevron.right" size={12} strokeWidth={2} />
    </span>
</MenuItemRow>
