<script lang="ts">
    import type { SettingsActionControl, SettingsRow } from "@crest/contracts";

    import SymbolIcon from "../SymbolIcon.svelte";
    import { Button } from "./controls";
    import type { SettingsPageModel } from "./SettingsPageModel.svelte";

    /** A row that is a button (`SettingsActionControl`), as the Mac's bordered buttons in a settings form. */
    let { row, control, page }: { row: SettingsRow; control: SettingsActionControl; page: SettingsPageModel } =
        $props();
</script>

<div class="settings-row" data-testid={row.item.accessibilityIdentifier ?? undefined}>
    <Button onClick={() => page.commit(control.action)} destructive={control.isDestructive} disabled={!row.isEnabled}>
        {#if control.symbol}<SymbolIcon name={control.symbol} size={13} />{/if}
        {control.title}
    </Button>
</div>
