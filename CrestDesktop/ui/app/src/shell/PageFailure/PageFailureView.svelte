<script lang="ts">
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { PageFailureModel } from "./PageFailureModel.svelte";
    import type { PageFailureSubject } from "./PageFailureSubject";

    /**
     * What a page card shows in place of a page whose navigation failed or
     * whose engine stopped, as the Mac's `BrowserWebPageFailureOverlay` shows
     * `BrowserNavigationFailureView`. Another Space's passing card draws it
     * still.
     */
    let { subject, passive }: { subject: PageFailureSubject; passive: boolean } = $props();

    const model = new PageFailureModel({
        get subject() {
            return subject;
        },
    });
</script>

<div class="page-failure" data-testid="navigation-failure" inert={passive}>
    <div class="content">
        <div class="status-icon" aria-hidden="true">
            <SymbolIcon name={model.symbol} size={35} strokeWidth={2.25} />
        </div>
        <div class="headline" role="alert">
            <h1 class="title">{model.title}</h1>
            <p class="message">{model.message}</p>
            <p class="code" aria-label={model.codeLabel}>{model.code}</p>
        </div>
        <section class="card suggestions">
            <h2 class="card-title">{model.suggestionsTitle}</h2>
            {#each model.suggestions as suggestion (suggestion)}
                <p class="suggestion">
                    <SymbolIcon name={PageFailureModel.suggestionSymbol} size={15} class="suggestion-mark" />
                    <span>{suggestion}</span>
                </p>
            {/each}
        </section>
        <div class="actions">
            <button
                type="button"
                class="action"
                aria-expanded={model.showsDetails}
                data-testid="navigation-failure-details"
                onclick={() => model.toggleDetails()}
            >
                <SymbolIcon name={model.detailsButtonSymbol} size={14} strokeWidth={2} />
                {model.detailsButtonTitle}
            </button>
            {#if model.canGoBack}
                <button
                    type="button"
                    class="action"
                    title={model.backHint}
                    data-testid="navigation-failure-back"
                    onclick={() => model.goBack()}
                >
                    <SymbolIcon name="chevron.backward" size={14} strokeWidth={2} />
                    {model.backTitle}
                </button>
            {/if}
            <span class="spacer"></span>
            <button
                type="button"
                class="action primary"
                title={model.retryHint}
                data-testid="navigation-failure-retry"
                onclick={() => model.retry()}
            >
                <SymbolIcon name="arrow.clockwise" size={14} strokeWidth={2} />
                {model.retryTitle}
            </button>
        </div>
        {#if model.showsDetails}
            <section class="card details" data-testid="navigation-failure-technical-details">
                <h2 class="card-title">{model.detailsTitle}</h2>
                <dl>
                    {#each model.detailRows as row (row.label)}
                        <div class="detail-row">
                            <dt>{row.label}</dt>
                            <dd>{row.value}</dd>
                        </div>
                    {/each}
                </dl>
            </section>
        {/if}
    </div>
</div>

<style>
    .page-failure {
        --failure-accent: light-dark(rgb(var(--crest-accent-light)), rgb(var(--crest-accent-dark)));
        --failure-ink: light-dark(var(--crest-ink), var(--crest-paper));
        position: absolute;
        inset: 0;
        overflow: auto;
        background: light-dark(rgb(var(--crest-canvas-light)), rgb(var(--crest-canvas-dark)));
        color: var(--failure-ink);
        font-family: var(--crest-font-system);
        -webkit-app-region: no-drag;
    }

    .content {
        display: flex;
        flex-direction: column;
        gap: 26px;
        max-width: 660px;
        padding: 72px 48px;
        margin-inline: auto;
    }

    .status-icon {
        display: grid;
        place-items: center;
        width: 72px;
        height: 72px;
        border-radius: 20px;
        background: color-mix(in srgb, var(--failure-accent) 12%, transparent);
        color: var(--failure-accent);
    }

    .headline {
        display: flex;
        flex-direction: column;
        gap: var(--crest-space-medium);
    }

    .title {
        margin: 0;
        font-family: var(--crest-font-display);
        font-weight: var(--crest-font-display-weight);
        font-size: 34px;
        line-height: 1.15;
    }

    .message {
        margin: 0;
        font-size: 14px;
        line-height: 1.45;
        opacity: 0.7;
    }

    .code {
        margin: 0;
        font-family: var(--crest-font-mono);
        font-size: 11px;
        opacity: 0.45;
        user-select: text;
    }

    .card {
        display: flex;
        flex-direction: column;
        gap: var(--crest-space-medium);
        padding: 18px;
        border-radius: var(--crest-radius-card);
        background: color-mix(in srgb, var(--failure-ink) 6%, transparent);
    }

    .card-title {
        margin: 0;
        font-size: 13px;
        font-weight: 600;
    }

    .suggestion {
        display: flex;
        align-items: flex-start;
        gap: var(--crest-space-small);
        margin: 0;
        font-size: 13px;
        line-height: 1.4;
    }

    .suggestion :global(.suggestion-mark) {
        flex: none;
        margin-top: 1px;
        color: var(--failure-accent);
    }

    .actions {
        display: flex;
        align-items: center;
        gap: var(--crest-space-medium);
    }

    .spacer {
        flex: 1 1 auto;
        min-width: 24px;
    }

    .action {
        display: inline-flex;
        align-items: center;
        gap: 6px;
        height: 30px;
        padding: 0 14px;
        border-radius: 15px;
        background: color-mix(in srgb, var(--failure-ink) 9%, transparent);
        color: var(--failure-ink);
        font: 500 13px var(--crest-font-system);
        transition: filter 100ms ease-in-out;
    }

    .action:hover {
        filter: brightness(1.12);
    }

    .action:active {
        filter: brightness(0.92);
    }

    .action.primary {
        background: var(--failure-accent);
        color: light-dark(rgb(var(--crest-canvas-light)), rgb(var(--crest-canvas-dark)));
    }

    .action:focus-visible {
        outline: 2px solid color-mix(in srgb, var(--failure-accent) 60%, transparent);
        outline-offset: 2px;
    }

    dl {
        display: flex;
        flex-direction: column;
        gap: var(--crest-space-small);
        margin: 0;
        user-select: text;
    }

    .detail-row {
        display: flex;
        justify-content: space-between;
        gap: var(--crest-space-medium);
    }

    dt {
        font-size: 11px;
        opacity: 0.6;
    }

    dd {
        margin: 0;
        font-family: var(--crest-font-mono);
        font-size: 11px;
        text-align: end;
        overflow-wrap: anywhere;
    }
</style>
