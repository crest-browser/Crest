<script lang="ts">
    import { type DefaultBrowserCheck, useDefaultBrowserCheck } from "../default-browser";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { Button, Row } from "./controls";

    /**
     * BrowserDefaultBrowserSection's row, as Windows offers it:
     * DefaultBrowserCheck's status, Open Settings… while Crest isn't the
     * default, and Check Again.
     */
    let { check, title }: { check: DefaultBrowserCheck; title: string } = $props();

    const status = $derived(useDefaultBrowserCheck(check).status);
    const isChecking = $derived(useDefaultBrowserCheck(check).isChecking);
</script>

<Row {title}>
    <span class="settings-buttons default-browser-control">
        {#if isChecking}
            <span class="default-browser-status quiet" data-testid="default-browser-status">
                <span class="settings-progress" aria-hidden="true"></span>
                Checking…
            </span>
        {:else}
            <span class={["default-browser-status", status.tone]} data-testid="default-browser-status">
                <SymbolIcon name={status.symbol} size={14} />
                {status.title}
            </span>
        {/if}
        {#if status.offersSettings}
            <Button onClick={() => check.openSettings()} disabled={!check.canOpenSettings}>Open Settings…</Button>
        {/if}
        <button
            type="button"
            class="settings-icon-button"
            title="Check Again"
            aria-label="Check Again"
            data-testid="check-default-browser-status"
            disabled={isChecking}
            onclick={() => void check.refresh()}
        >
            <SymbolIcon name="arrow.clockwise" size={13} />
        </button>
    </span>
</Row>
