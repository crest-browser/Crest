<script lang="ts">
    import { untrack } from "svelte";

    import type { SettingsRow } from "@crest/contracts";

    import { Button, Row } from "./controls";
    import type { FilterSettingsSource } from "./FilterListsModel";
    import { FilterListUpdatesModel } from "./FilterListUpdatesModel.svelte";

    /** When filter lists were last updated and the Update Now button (`SettingsSurface.filterListUpdates`). */
    let { row, session }: { row: SettingsRow; session: FilterSettingsSource } = $props();

    const updates = new FilterListUpdatesModel(untrack(() => session));
</script>

<Row title={row.title} testId={row.item.accessibilityIdentifier}>
    <span class="settings-secondary-text">{updates.updatedText}</span>
    <Button disabled={!row.isEnabled || updates.isUpdating} onClick={() => void updates.updateNow()}>
        {updates.updateNowTitle}
    </Button>
</Row>
