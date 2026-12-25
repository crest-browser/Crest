<script lang="ts">
    import type { UtilityListEmpty } from "@crest/contracts";

    import SymbolIcon from "../SymbolIcon.svelte";
    import type { UtilityListModel } from "./UtilityListModel.svelte";

    /**
     * What the Library says when it lists nothing, as the Mac's
     * BrowserUtilityListEmptyState: the core's symbol, title and description.
     * A click on it puts the Library away.
     */
    let { empty, list }: { empty: UtilityListEmpty; list: UtilityListModel } = $props();
</script>

<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
<div class="library-empty" data-testid="library-empty" onclick={(event) => list.dismissIfBlank(event)}>
    <SymbolIcon name={empty.symbol} size={30} />
    <strong>{empty.title}</strong>
    <span>{empty.description}</span>
</div>
