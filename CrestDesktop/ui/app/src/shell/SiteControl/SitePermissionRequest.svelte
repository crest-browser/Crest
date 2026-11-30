<script lang="ts">
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { WaitingPermission } from "../prompts/WaitingPermission";

    /**
     * A site's permission request waiting under Site Controls' header, as the
     * Mac's `SiteControlsWaitingItem` draws one (lines 105-142): what the site
     * asks beside the core's symbol, the site and the site it asks from inside,
     * Deny and Allow named in full for assistive technologies, and the switch
     * that remembers the answer in the Space. Nothing in it is the default, so
     * no key grants it.
     */
    let { waiting }: { waiting: WaitingPermission } = $props();
</script>

<div class="site-permission-request" role="group" aria-label={waiting.title} data-prompt-id={waiting.promptId}>
    <div class="site-permission-row">
        <SymbolIcon name={waiting.symbol} size={13} />
        <span class="site-permission-words">
            <span class="site-permission-title">{waiting.title}</span>
            {#each waiting.details as detail, index (index)}
                <span class="site-permission-detail">{detail}</span>
            {/each}
        </span>
        {#each waiting.buttons as button, index (index)}
            <button
                type="button"
                class={["setup-button", "site-permission-answer", button.isProminent && "primary"]}
                aria-label={button.accessibilityTitle ?? undefined}
                onpointerdown={(event) => waiting.beginPress(event)}
                onpointerup={(event) => waiting.finishPress(event, button)}
                onpointercancel={() => waiting.cancelPress()}
            >
                {button.title}
            </button>
        {/each}
    </div>
    <label class="site-permission-remember">
        <input type="checkbox" bind:checked={waiting.choice.remembers} />
        {waiting.rememberLabel}
    </label>
</div>

<style>
    .site-permission-request {
        display: flex;
        flex-direction: column;
        gap: 5px;
        padding: 7px var(--crest-space-small) 7px 10px;
        border-radius: var(--crest-radius-control);
        background: color-mix(in srgb, var(--prompt-ink) 7%, transparent);
        font-size: 11px;
    }

    .site-permission-row {
        display: flex;
        align-items: center;
        gap: calc(var(--crest-space-small) + 1px);
        color: var(--prompt-ink-secondary);
    }

    .site-permission-words {
        display: flex;
        flex: 1;
        flex-direction: column;
        gap: 1px;
        min-width: 0;
    }

    .site-permission-title {
        overflow: hidden;
        color: var(--prompt-ink);
        font-weight: 600;
        text-overflow: ellipsis;
        white-space: nowrap;
    }

    .site-permission-detail {
        overflow: hidden;
        text-overflow: ellipsis;
        white-space: nowrap;
    }

    .site-permission-row .site-permission-answer {
        flex: none;
    }

    .site-permission-remember {
        display: flex;
        align-items: center;
        gap: 6px;
        padding-left: calc(17px + var(--crest-space-small) + 1px);
    }
</style>
