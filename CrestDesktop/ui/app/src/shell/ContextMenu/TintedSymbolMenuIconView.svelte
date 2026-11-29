<script lang="ts">
    import type { TintedSymbolMenuIcon } from "@crest/contracts";

    import { css } from "../../branding";
    import SymbolIcon from "../../SymbolIcon.svelte";

    /** A menu row's SF Symbol in a colour of its own, as a folder's or group's row wears its colour. */
    let { icon }: { icon: TintedSymbolMenuIcon } = $props();

    const tint = $derived(css(icon.tint));
</script>

<span class="context-menu-tinted" style:color={tint}>
    <SymbolIcon name={icon.symbol} size={14} />
</span>
