<script lang="ts">
    import { untrack } from "svelte";

    import { type TabIconInput, TabIconPresentation } from "../../TabIconPresentation.svelte";
    import TabIconFace from "./TabIconFace.svelte";

    let props: TabIconInput & { size?: number } = $props();
    const icon = new TabIconPresentation(untrack(() => props));
</script>

<TabIconFace icon={icon.current} symbol={props.tab.symbol} guide={icon.isGuide} size={props.size ?? 16} />
