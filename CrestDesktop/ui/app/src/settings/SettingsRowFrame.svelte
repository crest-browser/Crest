<script lang="ts">
    import { type Snippet, untrack } from "svelte";

    import type { SettingsRow } from "@crest/contracts";

    import { Row } from "./controls";
    import type { SettingsPageModel } from "./SettingsPageModel";
    import { SettingsRowFrameModel } from "./SettingsRowFrameModel";

    let {
        row,
        page,
        htmlFor,
        children,
    }: {
        row: SettingsRow;
        page: SettingsPageModel;
        /** The control the title labels. */
        htmlFor?: string;
        children: Snippet;
    } = $props();

    const reset = $derived(row.reset);
    const frame = new SettingsRowFrameModel(untrack(() => page));
</script>

<Row
    title={row.title}
    subtitle={row.subtitle ?? undefined}
    {htmlFor}
    testId={row.item.accessibilityIdentifier}
    onReset={reset ? () => page.commits.commit(reset) : null}
    resetName={reset ? frame.resetName(row) : undefined}
    resetDisabled={!row.isEnabled}
    onContextMenu={(event) => frame.openMenu(row, event)}
>
    {#if row.note}
        <span
            class="settings-row-note"
            class:shown={row.note.applies}
            style:transition={frame.fade}
            aria-hidden={!row.note.applies}
        >
            {row.note.text}
        </span>
    {/if}
    {@render children()}
</Row>
