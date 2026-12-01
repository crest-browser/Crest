<script lang="ts">
    import type { PageState } from "@crest/contracts";

    import type { Browsing } from "../core/Browsing";
    import ChromeButton from "./ChromeButton.svelte";
    import type { CoreMenuPresenter } from "./ContextMenu/CoreMenuPresenter";
    import { NavigationButtonsModel } from "./NavigationButtonsModel.svelte";
    import { NavigationHistoryControl } from "./NavigationHistoryControl";
    import { RovingFocus } from "./RovingFocus";

    /**
     * Back, forward, and reload or stop, for the page the window shows, as the
     * Mac's sidebar draws them at its top trailing side: thin chevrons and the
     * circular arrow at the Mac's 15-point symbol size in 30-point targets,
     * bright while they can act. Back and Forward list their history when
     * right-clicked or held.
     */
    let {
        browsing,
        menus,
        windowId,
        page,
    }: { browsing: Browsing; menus: CoreMenuPresenter; windowId: string; page: PageState | null } = $props();

    const model = new NavigationButtonsModel({
        get browsing() {
            return browsing;
        },
        get menus() {
            return menus;
        },
        get windowId() {
            return windowId;
        },
        get page() {
            return page;
        },
    });
</script>

<!-- The span hears the right click and the held press, which a disabled button would swallow. -->
<div class="navigation-toolbar" role="toolbar" aria-label={model.toolbarLabel} {@attach RovingFocus.toolbar.attach()}>
    {#each NavigationHistoryControl.all as control (control.direction.name)}
        <span
            class="navigation-history-control"
            role="presentation"
            onpointerdown={(event) => model.press(control, event)}
            onpointermove={(event) => model.pointerMoved(event)}
            onpointerup={() => model.releaseHold()}
            onpointerleave={() => model.releaseHold()}
            oncontextmenu={(event) => model.openMenu(control, event)}
        >
            <ChromeButton
                symbol={control.symbol}
                label={control.label}
                disabled={!model.isAvailable(control)}
                className="navigation-button"
                size={23}
                onClick={() => model.navigate(control)}
            />
        </span>
    {/each}
    <ChromeButton
        symbol={model.reloadSymbol}
        label={model.reloadLabel}
        disabled={!model.hasPage}
        className="navigation-button"
        size={model.reloadSize}
        onClick={() => model.reloadOrStop()}
    />
</div>
