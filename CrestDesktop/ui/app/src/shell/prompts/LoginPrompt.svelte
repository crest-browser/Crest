<script lang="ts">
    import { untrack } from "svelte";

    import { glyphs } from "@crest/design";

    import { Presence } from "../../animation/Presence";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { LoginPromptModel } from "./LoginPromptModel.svelte";
    import type { LoginPrompts, PageLoginPrompt } from "./LoginPrompts.svelte";

    const props: { prompts: LoginPrompts; current: PageLoginPrompt } = $props();
    const model = new LoginPromptModel(
        untrack(() => props.prompts),
        {
            get current() {
                return props.current;
            },
        },
    );
</script>

<svelte:window onkeydown={(event) => model.press(event)} />

<div
    class="crest-popover login-prompt"
    class:anchored={model.anchored}
    class:with-header-dismiss={model.headerDismissLabel}
    role="dialog"
    aria-label={model.offer.title}
    style:left={model.position.left === undefined ? undefined : `${model.position.left}px`}
    style:top={model.position.top === undefined ? undefined : `${model.position.top}px`}
    style:visibility={model.position.visible ? undefined : "hidden"}
    style:transform-origin={model.entrance.origin}
    transition:Presence.transition|global={model.entrance}
    {@attach model.mount()}
>
    <header>
        <SymbolIcon name={model.symbol} />
        <strong>{model.offer.title}</strong>
        {#if model.headerDismissLabel}
            <button
                type="button"
                class="chrome-button"
                aria-label={model.headerDismissLabel}
                title={model.headerDismissLabel}
                onclick={() => model.dismiss()}
            >
                <SymbolIcon name="xmark" size={glyphs.rowClose.size} />
            </button>
        {/if}
    </header>
    <div class="offer-body">
        <small>{model.offer.origin}</small>
        {#if model.offer.footnote}<small>{model.offer.footnote}</small>{/if}
        <div class="choices">
            {#each model.offer.choices as choice (choice.handle)}
                <button
                    type="button"
                    class={["sheet-button", !model.anchored && "primary"]}
                    class:highlighted={model.highlights(choice.handle)}
                    onclick={() => model.choose(choice.handle)}
                >
                    <span>{choice.label}</span>
                    {#if choice.detail}<small>{choice.detail}</small>{/if}
                </button>
            {/each}
            {#if model.showsPasswordSettings}
                <button type="button" class="sheet-button" onclick={() => props.prompts.openSettings()}>
                    <SymbolIcon name="key" />Passwords…
                </button>
            {/if}
            {#if model.showsCardSettings}
                <button type="button" class="sheet-button" onclick={() => props.prompts.openPaymentCards()}>
                    <SymbolIcon name={model.symbol} />{model.cardSettingsTitle}
                </button>
            {/if}
            {#if model.offer.notNow}
                <button type="button" class="sheet-button" onclick={() => model.chooseNotNow()}>
                    {model.offer.notNow.label}
                </button>
            {/if}
            {#if model.offer.never}
                <button type="button" class="sheet-button" onclick={() => model.chooseNever()}>
                    {model.offer.never.label}
                </button>
            {/if}
            {#if model.actionDismissLabel}
                <button type="button" class="sheet-button" onclick={() => model.dismiss()}>
                    {model.actionDismissLabel}
                </button>
            {/if}
        </div>
    </div>
</div>

<style>
    .login-prompt {
        position: absolute;
        z-index: 4;
        inset-block-start: var(--crest-space-large);
        inset-inline-end: var(--crest-space-large);
        display: grid;
        gap: var(--crest-space-small);
        max-width: calc(100% - 2 * var(--crest-space-large));
        max-height: calc(100% - 2 * var(--crest-space-large));
        overflow: auto;
        padding: var(--crest-space-medium);
        border-radius: var(--crest-radius-panel);
        -webkit-app-region: initial;
    }

    .anchored {
        inset-inline-end: auto;
    }

    .with-header-dismiss {
        grid-template-columns: minmax(0, 1fr);
        grid-template-rows: auto minmax(0, 1fr);
        overflow: clip;
    }

    .offer-body {
        display: contents;
    }

    .with-header-dismiss .offer-body {
        display: grid;
        align-content: start;
        gap: var(--crest-space-small);
        overflow: auto;
    }

    .with-header-dismiss strong {
        overflow: hidden;
        text-overflow: ellipsis;
        white-space: nowrap;
    }

    header .chrome-button {
        flex: none;
        margin-inline-start: auto;
    }

    header,
    .choices {
        display: flex;
        gap: var(--crest-space-small);
        align-items: center;
    }

    .anchored .choices {
        display: grid;
    }

    small {
        color: var(--prompt-ink-secondary);
        overflow-wrap: anywhere;
    }

    button {
        -webkit-app-region: no-drag;
    }

    .highlighted {
        background: var(--site-tile-hover);
    }

    button small {
        margin-inline-start: var(--crest-space-small);
    }
</style>
