<script lang="ts">
    import type { SiteConnectionReading } from "@crest/contracts";

    import SymbolIcon from "../../SymbolIcon.svelte";

    /** The leading address control reads the same connection as Site Controls. */
    let {
        connection,
        onReview,
    }: {
        connection: SiteConnectionReading;
        onReview: () => void;
    } = $props();
</script>

<button
    type="button"
    class={["address-security", connection.isHazardous && "insecure"]}
    disabled={!connection.reviewTitle}
    aria-label={connection.addressTitle}
    title={connection.addressTitle}
    onclick={onReview}
>
    <SymbolIcon name={connection.addressSymbol} size={12} />
</button>
