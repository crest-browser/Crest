<script lang="ts">
    import type { Component } from "svelte";

    import { Catalog, type SettingsRow } from "@crest/contracts";

    /** About's app identity, with the system's icon and the running build's version. */
    let {
        row,
        version,
        details,
        identifier,
        icon,
        Icon,
    }: {
        row: SettingsRow;
        version: string;
        details?: string;
        identifier?: string;
        icon?: string;
        Icon?: Component<{ size: number }>;
    } = $props();
    const detailsID = $props.id();
</script>

<div class="settings-row settings-about">
    {#if Icon}
        <Icon size={56} />
    {:else if icon}
        <img src="data:image/png;base64,{icon}" width="56" height="56" alt="" />
    {/if}
    <div>
        <div class="settings-about-name" role="heading" aria-level="2">{row.title}</div>
        <div
            class="settings-about-version"
            title={identifier}
            aria-label={details ? Catalog.text("Version") : undefined}
            aria-describedby={details ? detailsID : undefined}
        >
            {version}
        </div>
        {#if details}<span hidden id={detailsID}>{details}</span>{/if}
    </div>
</div>
