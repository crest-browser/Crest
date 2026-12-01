<script lang="ts">
    import { untrack } from "svelte";

    import { motion as tokens } from "@crest/design";

    import SymbolIcon from "../SymbolIcon.svelte";
    import { type NoticeLayerSource, NoticesModel } from "./NoticesModel.svelte";

    let source: NoticeLayerSource = $props();
    const model = untrack(() => new NoticesModel(source));
</script>

<div class="spoken-status" role="status">{model.announcement}</div>
<div class="spoken-status" role="alert">{model.failure}</div>
<div class="notices">
    {#each model.notices as shown (shown.id)}
        <div
            class="notice"
            class:has-action={!!shown.action}
            in:model.fromTop={tokens.feedbackPresentation}
            out:model.fromTop={tokens.dismissal}
        >
            <SymbolIcon name={shown.symbol} size={15} />
            <span aria-label={shown.accessibilityLabel}>{shown.message}</span>
            {#if shown.action}
                <button type="button" class="notice-action" data-testid="notice-action" onclick={shown.action.perform}>
                    {shown.action.title}
                </button>
            {/if}
        </div>
    {/each}
</div>
