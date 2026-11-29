<script lang="ts">
    import { untrack } from "svelte";

    import type { SettingsRow, SettingsSegmentedControl } from "@crest/contracts";

    import { Row, Segmented } from "./controls";
    import type { SettingsPageModel } from "./SettingsPageModel.svelte";
    import { SettingsSegmentedChoice } from "./SettingsSegmentedChoice";

    /** A row that chooses one of a few options shown side by side (`SettingsSegmentedControl`), as the Mac's segmented pickers. */
    let { row, control, page }: { row: SettingsRow; control: SettingsSegmentedControl; page: SettingsPageModel } =
        $props();

    const choice = new SettingsSegmentedChoice(untrack(() => page));
</script>

<Row title={row.title} subtitle={row.subtitle ?? undefined} testId={row.item.accessibilityIdentifier}>
    <Segmented
        label={row.title}
        value={choice.selectedIn(control)}
        choices={choice.choicesIn(control)}
        disabled={!row.isEnabled}
        onChange={(option) => choice.choose(option)}
    />
</Row>
