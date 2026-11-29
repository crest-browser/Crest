<script lang="ts">
    import type { SettingsRow, SettingsSwitchControl } from "@crest/contracts";

    import { Row, Switch } from "./controls";
    import type { SettingsPageModel } from "./SettingsPageModel.svelte";

    /** A row whose value is on or off (`SettingsSwitchControl`), which Settings always draws as a switch. */
    let { row, control, page }: { row: SettingsRow; control: SettingsSwitchControl; page: SettingsPageModel } =
        $props();

    const id = $props.id();
</script>

<Row title={row.title} subtitle={row.subtitle ?? undefined} htmlFor={id} testId={row.item.accessibilityIdentifier}>
    <Switch {id} checked={control.isOn} disabled={!row.isEnabled} onChange={() => page.commit(control.toggle)} />
</Row>
