<script lang="ts">
    import { untrack } from "svelte";

    import BringPage from "../setup/pages/BringPage.svelte";
    import HomePage from "../setup/pages/HomePage.svelte";
    import ImportReviewPage from "../setup/pages/ImportReviewPage.svelte";
    import { SetupHomePageModel } from "../setup/pages/SetupHomePageModel.svelte";
    import SpacePage from "../setup/pages/SpacePage.svelte";
    import SpacesPage from "../setup/pages/SpacesPage.svelte";
    import { BringPageConnection } from "./BringPageConnection.svelte";
    import { HomePageConnection } from "./HomePageConnection.svelte";
    import { DocumentPage } from "./PageConnection";
    import { ReviewPageConnection } from "./ReviewPageConnection.svelte";
    import { SpacePageConnection } from "./SpacePageConnection.svelte";
    import { SpacesPageConnection } from "./SpacesPageConnection.svelte";
    import "../setup/setup.css";

    let { page }: { page: Exclude<DocumentPage, DocumentPage.settings> } = $props();
    const sources = {
        [DocumentPage.bring]: BringPageConnection,
        [DocumentPage.review]: ReviewPageConnection,
        [DocumentPage.spaces]: SpacesPageConnection,
        [DocumentPage.space]: SpacePageConnection,
        [DocumentPage.home]: HomePageConnection,
    };
    export const source = untrack(() => new sources[page]());
</script>

<div class="setup-window">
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
