<script lang="ts">
    import { untrack } from "svelte";

    import { motion as tokens } from "@crest/design";

    import SymbolIcon from "../SymbolIcon.svelte";
    import { type NoticeLayerSource, NoticesModel } from "./NoticesModel.svelte";

    let source: NoticeLayerSource = $props();
    const model = untrack(() => new NoticesModel(source));
</script>

<div class="notices" role="status" aria-live="polite">
    {#each model.notices as shown (shown.id)}
        <div class="notice" in:model.fromTop={tokens.feedbackPresentation} out:model.fromTop={tokens.dismissal}>
            <SymbolIcon name={shown.symbol} size={15} />
            <span aria-label={shown.accessibilityLabel}>{shown.message}</span>
        </div>
    {/each}
</div>
