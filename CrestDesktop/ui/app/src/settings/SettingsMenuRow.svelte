<script lang="ts">
    import { untrack } from "svelte";

    import type { SettingsMenuControl, SettingsRow } from "@crest/contracts";

    import { Row, Select } from "./controls";
    import { SettingsMenuChoice } from "./SettingsMenuChoice.svelte";
    import type { SettingsPageModel } from "./SettingsPageModel.svelte";

    /** A row that chooses one of several options from a menu (`SettingsMenuControl`). */
    let { row, control, page }: { row: SettingsRow; control: SettingsMenuControl; page: SettingsPageModel } = $props();

    const id = $props.id();
    const menu = new SettingsMenuChoice(untrack(() => page));
</script>

<Row title={row.title} subtitle={row.subtitle ?? undefined} htmlFor={id} testId={row.item.accessibilityIdentifier}>
    <Select {id} label={row.title} {control} {menu} disabled={!row.isEnabled} />
</Row>
