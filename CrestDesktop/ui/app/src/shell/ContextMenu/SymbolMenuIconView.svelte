<script lang="ts">
    import type { SymbolMenuIcon } from "@crest/contracts";
    import { glyphs } from "@crest/design";

    import SymbolIcon from "../../SymbolIcon.svelte";

    /** A menu row's SF Symbol, in the row's ink. */
    let { icon }: { icon: SymbolMenuIcon } = $props();
</script>

<SymbolIcon name={icon.symbol} role={glyphs.menu} />
