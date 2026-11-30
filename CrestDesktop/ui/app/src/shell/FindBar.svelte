<script lang="ts">
    import { FindLabel, formatFindLabelTextWithCounts } from "@crest/contracts";

    import SymbolIcon from "../SymbolIcon.svelte";
    import { focusShownPage } from "./PageCard.svelte";
    import type { PageFindSession } from "./PageFindSession.svelte";

    /**
     * Find in page, as the Mac's BrowserFindBar floats it over the page's top
     * trailing corner: the query, what the search found, the previous and next
     * match, and close. Every ask for find is a request for the field, even
     * while the bar shows; a bar finding again brings back leaves the keys with
     * the page. Return finds the next match and Shift+Return the previous;
     * Escape closes the bar and gives the page the keyboard back.
     */
    let { session }: { session: PageFindSession } = $props();

    const presented = $derived(session.presented);
    const focusRequest = $derived(session.focusRequest);
    const focusesQueryField = $derived(session.focusesQueryField);
    let field = $state<HTMLInputElement>();
    $effect(() => {
        const input = field;
        const asked = presented && focusesQueryField;
        void focusRequest;
        if (!asked) return;
        input?.focus();
        input?.select();
    });

    const close = (): void => {
        session.dismiss();
        requestAnimationFrame(focusShownPage);
    };
    // A key that composes text, as an input method's Enter does, is the field's.
    const onKeyDown = (event: KeyboardEvent): void => {
        if (event.isComposing) return;
        if (event.keyCode === 0x1b) {
            event.preventDefault();
            close();
            return;
        }
        if (event.keyCode === 0x0d && event.target === field && !event.ctrlKey && !event.altKey && !event.metaKey) {
            event.preventDefault();
            session.search(session.query, event.shiftKey);
        }
    };
    const hasQuery = $derived(session.query.length > 0);
    const status = $derived(session.reading.status);
    const count = $derived(session.reading.count);
</script>

{#snippet matchStatus()}
    {#if count}
        {@const { ordinal, total } = count}
        <span
            class="find-status"
            aria-label={formatFindLabelTextWithCounts(FindLabel.matchPositionSpoken, ordinal, total)}
            data-testid="find-result"
        >
            {formatFindLabelTextWithCounts(FindLabel.matchPosition, ordinal, total)}
        </span>
    {:else}
        <span
            class="find-status"
            class:failure={status.readsAsFailure}
            data-testid={status.label === null ? undefined : "find-result"}
        >
            {status.label}
        </span>
    {/if}
{/snippet}

{#if presented}
    <!-- svelte-ignore a11y_no_noninteractive_element_interactions -->
    <div
        class="find-bar"
        role="search"
        aria-label={FindLabel.findPrompt.text}
        data-testid="find-bar"
        onkeydown={onKeyDown}
    >
        <!-- Typing searches; the same text written back does not. -->
        <input
            bind:this={field}
            class="find-field"
            placeholder={FindLabel.findPrompt.text}
            aria-label={FindLabel.findPrompt.text}
            spellcheck={false}
            autocomplete="off"
            value={session.query}
            oninput={(event) =>
                event.currentTarget.value !== session.query && session.search(event.currentTarget.value)}
        />
        {@render matchStatus()}
        <button
            type="button"
            class="find-control"
            title={FindLabel.previousMatch.text}
            aria-label={FindLabel.previousMatch.text}
            disabled={!hasQuery}
            onclick={() => session.search(session.query, true)}
        >
            <SymbolIcon name="chevron.up" size={13} />
        </button>
        <button
            type="button"
            class="find-control"
            title={FindLabel.nextMatch.text}
            aria-label={FindLabel.nextMatch.text}
            disabled={!hasQuery}
            onclick={() => session.search(session.query)}
        >
            <SymbolIcon name="chevron.down" size={13} />
        </button>
        <button
            type="button"
            class="find-control"
            title={FindLabel.closeFind.text}
            aria-label={FindLabel.closeFind.text}
            onclick={close}
        >
            <SymbolIcon name="xmark" size={12} />
        </button>
    </div>
{/if}
