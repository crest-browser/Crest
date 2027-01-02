<script lang="ts">
    import { type SettingsRow, TextFormat, UpdateLabel } from "@crest/contracts";

    import SymbolIcon from "../SymbolIcon.svelte";

    /** About's What's New link, as the Mac's BrowserAboutSettingsPane draws it. */
    let { row, version, openCurrent }: { row: SettingsRow; version: string; openCurrent: () => void } = $props();
    const title = $derived(TextFormat.shared.format(UpdateLabel.thisReleaseNotes.text, [version]));
</script>

<button
    type="button"
    class="settings-row settings-link-row"
    data-testid={row.item.accessibilityIdentifier ?? undefined}
    disabled={!row.isEnabled}
    onclick={openCurrent}
>
    <SymbolIcon name="sparkles" size={18} />
    <span class="settings-row-title">{title}</span>
    <SymbolIcon name="arrow.up.right" size={12} class="settings-row-chevron" />
</button>
