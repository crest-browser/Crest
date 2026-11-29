<script lang="ts">
    import type { ShellTransport } from "@crest/core-client";

    import { DefaultBrowserCheck, useDefaultBrowserCheck } from "../default-browser";
    import { Group } from "./controls";
    import DefaultBrowserRow from "./DefaultBrowserRow.svelte";

    /**
     * BrowserDefaultBrowserSection, as Windows offers it: whether Crest is the
     * default browser, and why the system could not say beneath it. Setup's
     * last step shows it under its heading.
     */
    let { shell, title }: { shell: ShellTransport | null; title?: string } = $props();

    const check = $derived(new DefaultBrowserCheck(shell));
    const status = $derived(useDefaultBrowserCheck(check).status);
    const isChecking = $derived(useDefaultBrowserCheck(check).isChecking);
</script>

<Group {title} footer={!isChecking && status.message ? status.message : undefined}>
    <DefaultBrowserRow {check} title="Default browser" />
</Group>
