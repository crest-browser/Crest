<script lang="ts">
    import { untrack } from "svelte";

    import type { Session } from "../../Session";
    import ChromeButton from "../../shell/ChromeButton.svelte";
    import { Popover } from "../../shell/pickers";
    import { SpaceBoardMetrics } from "./SpaceBoardMetrics";
    import { SpaceBoardOptionsModel } from "./SpaceBoardOptionsModel.svelte";
    import type { SpaceBoardState } from "./SpaceBoardState.svelte";
    import { SpaceBoardText } from "./SpaceBoardText";

    /**
     * The Space manager's options button and its flyout, as the Mac's
     * `BrowserSpaceManagerOptionsButton`: "Animation", and a slider from
     * Instant to Normal for how fast the Space manager comes and goes, its
     * cards' slide and the window's crossfade into it alike.
     */
    let { session, state }: { session: Session; state: SpaceBoardState } = $props();
    const model = untrack(() => new SpaceBoardOptionsModel(session, state));
    const id = $props.id();
</script>

<ChromeButton
    symbol="slider.horizontal.3"
    label={SpaceBoardText.options}
    hasPopup="dialog"
    pressed={state.showsOptions}
    className="space-board-options-button"
    onClick={(button) => model.open(button)}
/>
{#if model.shownAnchor}
    <Popover
        anchor={model.shownAnchor}
        label={SpaceBoardText.options}
        edge="bottom"
        className="space-board-options"
        onClose={() => model.close()}
    >
        <div class="space-board-options-content" style:width="{SpaceBoardMetrics.optionsWidth}px">
            <label class="space-board-options-heading" for={id}>{SpaceBoardText.animation}</label>
            <div class="space-board-options-slider">
                <span>{SpaceBoardText.instant}</span>
                <input
                    {id}
                    type="range"
                    class="settings-appearance-slider"
                    data-testid="space-manager-animation"
                    style:--filled={model.filled}
                    min={model.number.minimum}
                    max={model.number.maximum}
                    step={model.number.step ?? 0.05}
                    value={model.value}
                    oninput={(event) => model.pick(event.currentTarget.valueAsNumber)}
                />
                <span>{SpaceBoardText.normal}</span>
            </div>
        </div>
    </Popover>
{/if}
