<script lang="ts">
    import type { SettingsMenuControl, SettingsRow } from "@crest/contracts";

    import { Row, Select } from "./controls";
    import { SettingsMenuChoice } from "./SettingsMenuChoice";
    import type { SettingsPageModel } from "./SettingsPageModel.svelte";

    /** A row that chooses one of several options from a menu (`SettingsMenuControl`). */
    let { row, control, page }: { row: SettingsRow; control: SettingsMenuControl; page: SettingsPageModel } = $props();

    const id = $props.id();
    const menu = $derived(new SettingsMenuChoice(control, page));
</script>

<Row title={row.title} subtitle={row.subtitle ?? undefined} htmlFor={id} testId={row.item.accessibilityIdentifier}>
    <Select {id} label={row.title} {menu} disabled={!row.isEnabled} />
</Row>
