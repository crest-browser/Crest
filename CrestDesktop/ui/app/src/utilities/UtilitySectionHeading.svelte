<script lang="ts">
    import type { Attachment } from "svelte/attachments";

    import type { UtilityListSection } from "@crest/contracts";

    let {
        section,
        id,
        observeSize,
    }: {
        section: UtilityListSection;
        id?: string;
        observeSize?: Attachment<HTMLHeadingElement>;
    } = $props();
</script>

<h3 class="utility-section-title" {id} {@attach observeSize}>
    {section.title}
    {#if section.caption}<span class="utility-section-caption">{section.caption}</span>{/if}
</h3>
