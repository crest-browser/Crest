<script lang="ts">
    import { untrack } from "svelte";

    import type { Session } from "../../Session";
    import ChromeButton from "../../shell/ChromeButton.svelte";
    import { ChromeButtonPress } from "../../shell/ChromeButtonPress";
    import Popover from "../../shell/pickers/Popover.svelte";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { UtilityListModel } from "../UtilityListModel.svelte";
    import type { UtilityPresentation } from "../UtilityPresentation.svelte";
    import { LibraryFiltersModel } from "./LibraryFiltersModel.svelte";

    let {
        session,
        list,
        presentation,
    }: { session: Session; list: UtilityListModel; presentation: UtilityPresentation } = $props();
    const model = untrack(() => new LibraryFiltersModel(session, list, presentation));
</script>

<div class="library-controls">
    <button
        type="button"
        class="chrome-button"
        aria-label={model.filterLabel}
        title={LibraryFiltersModel.add}
        onclick={(event) => model.open(event.currentTarget)}
        {@attach ChromeButtonPress.surface}
    >
        <span class="heading">{LibraryFiltersModel.filters}</span><SymbolIcon name="plus.circle" size={14} />
    </button>
    <div class="spacer"></div>
    {#if model.count}
        <button
            type="button"
            class="chrome-button"
            onclick={(event) => model.confirm(event.currentTarget)}
            {@attach ChromeButtonPress.surface}
        >
            <SymbolIcon name="trash" size={13} />{LibraryFiltersModel.clear}
            {model.count}
        </button>
    {/if}
    <ChromeButton
        symbol={model.nextLayout.symbol}
        label={model.nextLayout.showTitle}
        size={14}
        onClick={() => model.switchLayout()}
    />
</div>
{#if model.chips.length}
    <div class="chip-strip">
        <div class="chips">
            {#each model.chips as chip (chip)}
                <div class="chip">
                    <button
                        class="chrome-button"
                        type="button"
                        title={model.label(chip)}
                        onclick={(event) => model.open(event.currentTarget, chip)}
                        {@attach ChromeButtonPress.surface}
                    >
                        <SymbolIcon name={chip.field.symbol} size={12} /><span>{model.label(chip)}</span>
                    </button>
                    <button
                        class="chrome-button"
                        type="button"
                        aria-label={model.removeLabel(chip)}
                        onclick={() => model.remove(chip)}
                        {@attach ChromeButtonPress.surface}
                    >
                        <SymbolIcon name="xmark" size={11} />
                    </button>
                </div>
            {/each}
        </div>
        {#if model.hasSeveral}
            <button
                class="chrome-button"
                type="button"
                onclick={() => model.reset()}
                {@attach ChromeButtonPress.surface}
            >
                {LibraryFiltersModel.reset}
            </button>
        {/if}
    </div>
{/if}

{#if model.anchor}
    <Popover anchor={model.anchor} label={model.filterLabel} onClose={() => model.close()}>
        <div class="filter-panel">
            {#if model.review}
                <strong>{model.review.title}</strong>
                {#if model.review.scope}<span>{model.review.scope}</span>{/if}
                {#each model.review.lines as line (line)}<p>{line}</p>{/each}
                <div class="controls">
                    <button
                        type="button"
                        class="chrome-button"
                        onclick={() => model.close()}
                        {@attach ChromeButtonPress.surface}
                    >
                        {LibraryFiltersModel.cancel}
                    </button>
                    <button
                        type="button"
                        class="chrome-button destructive"
                        onclick={() => model.clear()}
                        {@attach ChromeButtonPress.surface}
                    >
                        {LibraryFiltersModel.clear}
                        {model.review.count}
                    </button>
                </div>
            {:else if model.field}
                <button
                    type="button"
                    class="chrome-button back"
                    onclick={() => model.back()}
                    {@attach ChromeButtonPress.surface}
                >
                    <SymbolIcon name="chevron.left" size={14} />{model.showsRange
                        ? LibraryFiltersModel.dateRange
                        : model.field.label}
                </button>
                {#if model.canExclude}
                    <div class="mode">
                        <button
                            type="button"
                            class="chrome-button"
                            aria-pressed={!model.excluded}
                            onclick={() => model.setExcluded(false)}
                            {@attach ChromeButtonPress.surface}
                        >
                            {LibraryFiltersModel.include}
                        </button>
                        <button
                            type="button"
                            class="chrome-button"
                            aria-pressed={model.excluded}
                            onclick={() => model.setExcluded(true)}
                            {@attach ChromeButtonPress.surface}
                        >
                            {LibraryFiltersModel.exclude}
                        </button>
                    </div>
                {/if}
                {#if model.showsRange}
                    <div class="range">
                        <label>
                            {LibraryFiltersModel.from}<input type="date" max={model.today} bind:value={model.start} />
                        </label>
                        <label>
                            {LibraryFiltersModel.through}<input
                                type="date"
                                min={model.start}
                                max={model.today}
                                bind:value={model.end}
                            />
                        </label>
                    </div>
                    <div class="controls">
                        <button
                            class="chrome-button"
                            type="button"
                            disabled={!model.validRange}
                            onclick={() => model.apply()}
                            {@attach ChromeButtonPress.surface}
                        >
                            {LibraryFiltersModel.apply}
                        </button>
                    </div>
                {:else}
                    {#each model.field.choices as choice (choice.name)}
                        <button
                            type="button"
                            class="chrome-button"
                            onclick={() => model.apply(choice)}
                            {@attach ChromeButtonPress.surface}
                        >
                            <SymbolIcon name={choice.symbol} size={14} />{choice.title}
                            {#if model.selected(choice)}<span class="spacer"></span><SymbolIcon
                                    name="checkmark"
                                    size={12}
                                />{/if}
                        </button>
                    {/each}
                    {#if model.field.offersRange}
                        <button
                            type="button"
                            class="chrome-button"
                            onclick={() => model.showRange()}
                            {@attach ChromeButtonPress.surface}
                        >
                            <SymbolIcon name="calendar.badge.clock" size={14} />{LibraryFiltersModel.customRange}
                            <span class="spacer"></span>
                            <SymbolIcon name="chevron.right" size={11} />
                        </button>
                    {/if}
                {/if}
                {#if model.acceptsText}
                    <form onsubmit={(event) => model.submit(event)}>
                        <input
                            type="text"
                            aria-label={model.field.label}
                            placeholder={model.field.label}
                            bind:value={model.value}
                            autocomplete="off"
                            {@attach LibraryFiltersModel.focus}
                        />
                        <button
                            class="chrome-button"
                            type="submit"
                            disabled={!model.hasValue}
                            {@attach ChromeButtonPress.surface}
                        >
                            {LibraryFiltersModel.apply}
                        </button>
                    </form>
                    {#if model.field.suggestsHosts}
                        <div class="suggestions">
                            {#each model.websites as website (website)}
                                <button
                                    class="chrome-button"
                                    type="button"
                                    onclick={() => model.apply(null, website)}
                                    {@attach ChromeButtonPress.surface}
                                >
                                    <SymbolIcon name="globe" size={14} /><span>{website}</span>
                                </button>
                            {/each}
                        </div>
                    {/if}
                {/if}
            {:else}
                <strong>{model.filterLabel}</strong>
                <div class="shortcuts">
                    {#each model.shortcuts as field (field.name)}
                        <button
                            type="button"
                            class="chrome-button"
                            class:date={field.offersRange}
                            onclick={() => model.choose(field)}
                            {@attach ChromeButtonPress.surface}
                        >
                            <SymbolIcon name={field.symbol} size={15} />{field.label}
                            {#if model.applied(field)}<SymbolIcon name="checkmark" size={12} />{/if}
                        </button>
                    {/each}
                </div>
                {#each model.fields as field (field.name)}
                    <button
                        type="button"
                        class="chrome-button"
                        onclick={() => model.choose(field)}
                        {@attach ChromeButtonPress.surface}
                    >
                        <span class="field-icon"><SymbolIcon name={field.symbol} size={14} /></span>{field.label}
                        <span class="spacer"></span>
                        {#if model.applied(field)}<SymbolIcon name="checkmark" size={12} />{/if}
                        <span class="arrow"><SymbolIcon name="chevron.right" size={11} /></span>
                    </button>
                {/each}
            {/if}
        </div>
    </Popover>
{/if}

<style>
    .library-controls,
    .chip-strip,
    .chips,
    .chip,
    .controls,
    form,
    label {
        display: flex;
        align-items: center;
        gap: var(--crest-space-extraSmall);
    }
    .library-controls,
    .chip-strip {
        flex: none;
        font: var(--crest-type-note);
        margin-block-start: var(--crest-space-small);
    }
    .library-controls {
        container-type: inline-size;
    }
    .spacer {
        flex: 1;
    }
    .heading {
        padding-inline-start: var(--crest-space-extraSmall);
        font-weight: 600;
    }
    .chrome-button {
        display: flex;
        align-items: center;
        gap: var(--crest-space-extraSmall);
        padding-inline: var(--crest-space-small);
        width: auto;
        min-width: 0;
        min-height: var(--crest-sidebar-pointer-target);
        font: inherit;
        white-space: nowrap;
    }
    .chrome-button span {
        overflow: hidden;
        text-overflow: ellipsis;
    }
    .chip {
        position: relative;
        border-radius: var(--crest-radius-pill);
        background: rgb(var(--primary-rgb) / var(--crest-opacity-quiet-button-rest));
        max-width: 100%;
        gap: 0;
    }
    .chip button:first-child {
        border-radius: inherit;
        padding-inline: var(--crest-space-medium) var(--crest-sidebar-pointer-target);
    }
    .chip button:last-child {
        position: absolute;
        inset-inline-end: 0;
        width: var(--crest-sidebar-pointer-target);
        border-radius: var(--crest-radius-pill);
        padding: 0;
        justify-content: center;
    }
    .chip button:last-child::after {
        inset: var(--crest-space-extraSmall);
    }
    .chip-strip > button {
        flex: none;
    }
    .chips {
        min-width: 0;
        flex-wrap: wrap;
        max-height: 100px;
        overflow: auto;
    }
    .filter-panel {
        display: flex;
        flex-direction: column;
        gap: var(--crest-space-extraSmall);
        padding: var(--crest-space-small);
        width: min(268px, 85vw);
        overscroll-behavior: contain;
        max-height: min(350px, 75vh);
        overflow: auto;
        overflow-wrap: anywhere;
        color: var(--prompt-ink);
        font: var(--crest-type-note);
    }
    .filter-panel button {
        color: inherit;
        justify-content: flex-start;
        flex: none;
    }
    .filter-panel strong {
        padding: var(--crest-space-extraSmall) var(--crest-space-small);
    }
    .back {
        font-weight: 600;
    }
    .shortcuts,
    .mode {
        display: flex;
        gap: var(--crest-space-extraSmall);
        margin-bottom: var(--crest-space-extraSmall);
    }
    .mode button {
        flex: 1;
        justify-content: center;
    }
    .mode button[aria-pressed="true"] {
        background-color: rgb(var(--primary-rgb) / var(--crest-opacity-quiet-button-rest));
        color: var(--status-info);
        font-weight: 600;
    }
    .shortcuts button {
        flex: 1;
        justify-content: center;
        min-height: 36px;
        font-weight: 500;
        background-color: rgb(var(--primary-rgb) / var(--crest-opacity-quiet-button-rest));
    }
    .field-icon,
    .arrow {
        display: grid;
        place-items: center;
    }
    .field-icon,
    .shortcuts button :global(svg) {
        color: var(--status-info);
    }
    .shortcuts .date :global(svg) {
        color: var(--status-warning);
    }
    .arrow {
        color: var(--prompt-ink-secondary);
    }
    .suggestions {
        overflow-y: auto;
        overscroll-behavior: contain;
    }
    .suggestions button {
        width: 100%;
    }
    form {
        flex: none;
    }
    .filter-panel p {
        margin: var(--crest-space-extraSmall);
        color: var(--prompt-ink-secondary);
    }
    .controls {
        justify-content: flex-end;
    }
    .controls .destructive {
        color: var(--status-danger);
    }
    .range {
        display: grid;
        grid-template-columns: auto 1fr;
        gap: var(--crest-space-small);
        padding: var(--crest-space-small);
    }
    .range label {
        display: grid;
        grid-column: 1 / -1;
        grid-template-columns: subgrid;
    }
    .range input {
        border-radius: var(--crest-radius-compact);
    }
    input {
        min-width: 0;
        font: inherit;
        color: inherit;
    }
    input[type="text"],
    input[type="date"] {
        flex: 1;
        background: var(--prompt-surface);
        border: var(--crest-layout-hairline) solid var(--prompt-border);
        padding: var(--crest-space-extraSmall);
    }
    @container (width < 235px) {
        .heading {
            display: none;
        }
    }
</style>
