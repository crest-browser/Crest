<script lang="ts">
    import { type AppearanceNumber, SetAppearanceNumber } from "@crest/contracts";

    import type { Session } from "../../boot";
    import { send } from "../preferences.svelte";
    import Row from "./Row.svelte";

    let {
        session,
        title,
        id,
        number,
        value,
        unit,
        multiplier = 1,
        zero,
        labels,
        disabled = false,
    }: {
        session: Session;
        title: string;
        id: string;
        number: AppearanceNumber;
        value: number;
        unit: string;
        multiplier?: number;
        disabled?: boolean;
        zero?: string;
        labels?: Readonly<Record<number, string>>;
    } = $props();
    const uid = $props.id();
    const inputId = $derived(uid + "-" + id);
    const display = $derived(Math.round(value * multiplier));
    const readout = $derived(labels?.[display] ?? (value === 0 && zero ? zero : String(display) + unit));
</script>

<Row
    {title}
    htmlFor={inputId}
    onReset={disabled || value === number.standard
        ? null
        : () => send(session, SetAppearanceNumber({ number, value: number.standard }))}
>
    <input
        id={inputId}
        data-testid={id}
        {disabled}
        class="settings-appearance-slider"
        style:--filled={(100 * (value - number.minimum)) / (number.maximum - number.minimum) + "%"}
        type="range"
        min={number.minimum}
        max={number.maximum}
        step={number.step ?? "any"}
        {value}
        aria-valuetext={readout}
        oninput={(event) => send(session, SetAppearanceNumber({ number, value: event.currentTarget.valueAsNumber }))}
    />
    <span class="forge-readout">{readout}</span>
</Row>
