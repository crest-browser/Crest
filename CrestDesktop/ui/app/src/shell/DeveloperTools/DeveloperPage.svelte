<script lang="ts">
    import { type Snippet, untrack } from "svelte";

    import type { CommandContext } from "@crest/contracts";

    import type { Session } from "../../Session";
    import type { CoreMenuPresenter } from "../ContextMenu/CoreMenuPresenter";
    import { DeveloperInspector } from "./DeveloperInspector.svelte";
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
        surface: Snippet<[boolean]>;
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
        {#if model.inspector.contentId}
            <embed
                class="developer-inspector"
                type="application/x-chromium-surface-embed"
                data-content-id={model.inspector.contentId}
                aria-label={DeveloperInspector.label}
                tabindex="0"
            />
        {/if}
        <div class="developer-inspected-page" style={model.inspector.pageStyle}>
            <div class="developer-surface" style={model.surfaceStyle}>
                {@render surface(!!model.viewport)}
                {#if model.commandSelection}
                    <RegionCaptureOverlay page={model} />
                {/if}
            </div>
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

    .developer-inspector,
    .developer-inspected-page,
    .developer-surface {
        position: absolute;
        inset: 0;
        overflow: hidden;
    }

    .developer-inspector {
        width: 100%;
        height: 100%;
        border: 0;
    }
</style>
