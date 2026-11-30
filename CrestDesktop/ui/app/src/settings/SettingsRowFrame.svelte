<script lang="ts">
    import { type Snippet, untrack } from "svelte";

    import type { SettingsRow } from "@crest/contracts";
    import { motion as tokens } from "@crest/design";

    import { Presence } from "../animation/Presence";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { Row } from "./controls";
    import type { SettingsPageModel } from "./SettingsPageModel.svelte";
    import { SettingsRowFrameModel } from "./SettingsRowFrameModel";

    /**
     * A row of a page the core describes around its control, as the Mac's
     * `CrestSettingRow`: its title and the line under it, the reset in a slot
     * beside the title that keeps its place whether or not it shows, the
     * core's note before the control, and the row's menu with its reset.
     */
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

    const frame = new SettingsRowFrameModel(untrack(() => page));
</script>

{#snippet reset()}
    <button
        type="button"
        class={["settings-row-reset", "settings-row-reset-slot", frame.showsReset(row) && "shown"]}
        style:transition={frame.fade}
        aria-label={frame.resetName(row)}
        title={frame.resetName(row)}
        inert={!frame.showsReset(row)}
        disabled={!row.isEnabled}
        onclick={() => frame.reset(row)}
    >
        <SymbolIcon name="arrow.counterclockwise" size={10} strokeWidth={2.75} />
    </button>
{/snippet}

<Row
    title={row.title}
    subtitle={row.subtitle ?? undefined}
    {htmlFor}
    testId={row.item.accessibilityIdentifier}
    accessory={reset}
    onContextMenu={(event) => frame.openMenu(row, event)}
>
    {#if row.note}
        <span
            class="settings-row-note shown"
            in:Presence.transition={{ pose: { opacity: 0 }, timing: tokens.surface }}
            out:Presence.transition={{ pose: { opacity: 0 }, timing: tokens.surface }}
        >
            {row.note}
        </span>
    {/if}{@render children()}
</Row>
