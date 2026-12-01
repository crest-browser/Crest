<script lang="ts">
    import type { SiteBlockingReading } from "@crest/contracts";
    import { glyphs } from "@crest/design";

    import { Switch } from "../../settings/controls";
    import SymbolIcon from "../../SymbolIcon.svelte";

    /** The Settings switch and labels the core prepared for the document. */
    let { reading, onToggle }: { reading: SiteBlockingReading; onToggle: () => void } = $props();
</script>

<div class="site-control-divider"></div>
<div class="site-blocking">
    <span class="site-permission-label">
        <SymbolIcon name="shield" role={glyphs.row} />
        {reading.title}
    </span>
    <Switch
        checked={reading.switch.isOn}
        label={reading.accessibilityTitle}
        title={reading.accessibilityTitle}
        classes="site-blocking-switch"
        knobClass="site-blocking-knob"
        onChange={onToggle}
    />
</div>
