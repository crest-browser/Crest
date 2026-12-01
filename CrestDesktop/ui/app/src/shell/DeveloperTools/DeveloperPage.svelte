<script lang="ts">
    import { type Snippet, untrack } from "svelte";

    import type { CommandContext } from "@crest/contracts";

    import type { Session } from "../../Session";
    import type { CoreMenuPresenter } from "../ContextMenu/CoreMenuPresenter";
    import { DeveloperPageModel } from "./DeveloperPageModel.svelte";
    import DeveloperToolbar from "./DeveloperToolbar.svelte";
    import RegionCaptureOverlay from "./RegionCaptureOverlay.svelte";

    let {
        session,
        pageId,
        active,
        showsFailure = false,
        commands,
        menus,
        surface,
    }: {
        session: Session;
        pageId: string;
        active: boolean;
        showsFailure?: boolean;
        commands: { forPage(pageId: string): CommandContext };
        menus: CoreMenuPresenter;
        surface: Snippet;
    } = $props();

    const model = untrack(
        () =>
            new DeveloperPageModel(
                session,
                pageId,
                {
                    get active() {
                        return active;
                    },
                    get showsFailure() {
                        return showsFailure;
                    },
                },
                commands,
                menus,
            ),
    );
</script>

<div class="developer-page">
    {#if model.visible}
        <DeveloperToolbar {model} />
    {/if}
    <div class="developer-available" bind:clientWidth={model.surfaceWidth} bind:clientHeight={model.surfaceHeight}>
        <div class="developer-surface" style={model.surfaceStyle}>
            {@render surface()}
            {#if model.commandSelection}
                <RegionCaptureOverlay page={model} />
            {/if}
        </div>
    </div>
</div>

<style>
    .developer-page {
        position: absolute;
        inset: 0;
        display: flex;
        flex-direction: column;
        -webkit-app-region: initial;
    }

    .developer-available {
        position: relative;
        flex: 1;
        min-height: 0;
        overflow: hidden;
    }

    .developer-surface {
        position: absolute;
        inset: 0;
        overflow: hidden;
    }
</style>
