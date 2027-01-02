<script lang="ts">
    import { untrack } from "svelte";

    import type { SettingsNumberControl, SettingsRow } from "@crest/contracts";

    import type { SettingsPageModel } from "./SettingsPageModel";
    import SettingsRowFrame from "./SettingsRowFrame.svelte";
    import { SettingsSlider } from "./SettingsSlider.svelte";

    /** A row whose value is a number chosen with a slider (`SettingsNumberControl`), as the Mac's CrestSettingSlider. */
    let { row, control, page }: { row: SettingsRow; control: SettingsNumberControl; page: SettingsPageModel } =
        $props();

    const id = $props.id();
    const slider = new SettingsSlider(untrack(() => page));
    const value = $derived(slider.value(control.value));
    const readout = $derived(slider.readout(control));
</script>

<SettingsRowFrame {row} {page} htmlFor={id}>
    <input
        {id}
        type="range"
        class="settings-appearance-slider"
        disabled={!row.isEnabled}
        style:--filled={slider.filled(control, value)}
        min={control.minimum}
        max={control.maximum}
        step={control.step ?? "any"}
        {value}
        aria-valuetext={readout}
        onpointerdown={() => slider.grab()}
        oninput={(event) => slider.pick(control.target, event.currentTarget.valueAsNumber)}
        onpointerup={() => slider.release()}
        onpointercancel={() => slider.release()}
        onchange={() => slider.release()}
    />
    <span class="forge-readout">{readout}</span>
</SettingsRowFrame>
