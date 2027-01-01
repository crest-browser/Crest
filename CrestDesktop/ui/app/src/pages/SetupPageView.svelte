<script lang="ts">
    import { untrack } from "svelte";

    import { InternalPageKind } from "@crest/contracts";

    import BringPage from "../setup/pages/BringPage.svelte";
    import HomePage from "../setup/pages/HomePage.svelte";
    import ImportReviewPage from "../setup/pages/ImportReviewPage.svelte";
    import { SetupHomePageModel } from "../setup/pages/SetupHomePageModel.svelte";
    import SpacePage from "../setup/pages/SpacePage.svelte";
    import SpacesPage from "../setup/pages/SpacesPage.svelte";
    import Paper from "../setup/paper/Paper.svelte";
    import { BringPageConnection } from "./BringPageConnection.svelte";
    import { HomePageConnection } from "./HomePageConnection.svelte";
    import { ReviewPageConnection } from "./ReviewPageConnection.svelte";
    import { SpacePageConnection } from "./SpacePageConnection.svelte";
    import { SpacesPageConnection } from "./SpacesPageConnection.svelte";
    import "../setup/setup.css";

    let { page }: { page: InternalPageKind } = $props();
    const sources = {
        [InternalPageKind.bring.tag]: BringPageConnection,
        [InternalPageKind.review.tag]: ReviewPageConnection,
        [InternalPageKind.spaces.tag]: SpacesPageConnection,
        [InternalPageKind.space.tag]: SpacePageConnection,
        [InternalPageKind.home.tag]: HomePageConnection,
    };
    export const source = untrack(() => new sources[page.tag]());
</script>

<div class="setup-window">
    <Paper />
    <div class="setup-page">
        {#if source instanceof BringPageConnection}
            <BringPage model={source} />
        {:else if source instanceof ReviewPageConnection}
            <ImportReviewPage model={source} />
        {:else if source instanceof SpacesPageConnection}
            <SpacesPage makePage={() => source} />
        {:else if source instanceof SpacePageConnection}
            {#if source.spaceId}<SpacePage session={source} spaceId={source.spaceId} title={source.title} />{/if}
        {:else}
            <HomePage makePage={() => new SetupHomePageModel(source)} />
        {/if}
    </div>
</div>
