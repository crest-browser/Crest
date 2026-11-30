<script lang="ts" module>
    import { ShownPage } from "./ShownPage";

    /** Compatibility re-export for callers not yet moved to `ShownPage`. */
    export const focusShownPage = ShownPage.focus;
</script>

<script lang="ts">
    import { type Snippet, untrack } from "svelte";

    import type { Session } from "../boot";
    import type { Timing } from "../motion";
    import type { PageStill } from "../spaces/PageStills";
    import EmbeddedPage from "./EmbeddedPage.svelte";
    import { PageCardModel } from "./PageCardModel.svelte";

    /**
     * The page card, clipped to Crest's corners. Inside Crest's Chromium it holds
     * the page's own surface, embedded into this document, so the card clips,
     * layers over and animates the page as SwiftUI does the Mac's page view. In
     * an ordinary browser frames stand in, and every live page keeps its frame so
     * moving between tabs keeps each page's state. What the page asks of the
     * person (`children`) layers over it.
     */
    let {
        session,
        pageId,
        startPage,
        passive = false,
        focused = true,
        transition,
        children,
    }: {
        session: Session;
        /** The page the card shows, or null where the tab shows none. */
        pageId: string | null;
        /** The Start Page the card shows in place of a page, or null. */
        startPage: Snippet | null;
        /** Whether the card is another Space's, drawn still while the Space pager passes it. */
        passive?: boolean;
        /** Whether the card is the one of a split the window's chrome speaks for, which takes the keyboard. */
        focused?: boolean;
        /** How the card moves into a new place: the row's choice, or the window chrome's. */
        transition?: Timing;
        children?: Snippet;
    } = $props();

    const model = new PageCardModel(
        untrack(() => session),
        {
            get pageId() {
                return pageId;
            },
            get hasStartPage() {
                return startPage !== null;
            },
            get passive() {
                return passive;
            },
            get focused() {
                return focused;
            },
            get transition() {
                return transition;
            },
        },
    );
</script>

<!-- A page's still, at its card's size in CSS pixels, so each of its pixels lands on one of the screen's. -->
{#snippet stillImage(image: PageStill, going: boolean, onGone?: () => void)}
    <img
        class={`page-still${going ? " going" : ""}`}
        src={image.url}
        alt=""
        draggable={false}
        style:width="{image.width}px"
        style:height="{image.height}px"
        ontransitionend={going ? onGone : undefined}
    />
{/snippet}

<!--
  A development browser's stand-in for embedded pages: frames, which the
  focused card keeps for every live page so moving between tabs keeps each
  page's state, and a split's other cards for their own page alone.
-->
{#snippet framedPages()}
    {#each model.framedPages as page (page.id)}
        <iframe
            class="page-frame"
            sandbox="allow-forms allow-scripts"
            src={page.url}
            title={page.url}
            data-hidden={page.id === pageId ? undefined : ""}
            style:visibility={page.id === pageId ? "visible" : "hidden"}
            style:zoom={page.frameZoom}
        ></iframe>
    {/each}
{/snippet}

<main
    bind:this={model.card}
    class={`page-card${model.clear ? " clear" : ""}${passive ? " passive" : ""}${model.still ? " still" : ""}`}
>
    {#if model.usesEmbeddedSurface}
        {#if !model.waiting}
            <EmbeddedPage {session} {pageId} passive={passive || !focused} asleep={!!model.still} />
        {/if}
    {:else}
        {#if !passive}
            {@render framedPages()}
        {/if}
    {/if}
    {#if model.still}
        {@render stillImage(model.still, false)}
    {/if}
    {#if model.cover}
        {@render stillImage(model.cover.still, model.cover.going, () => model.coverGone())}
    {/if}
    {@render startPage?.()}
    {@render children?.()}
    {#if model.held}
        <div class="page-cover"></div>
    {/if}
</main>
