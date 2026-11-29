<script lang="ts">
    import type { Intent, SettingsConfirmedCommit, SpaceDeletionSuccessor } from "@crest/contracts";

    import { Sheet } from "../shell/prompts/PromptSheet";

    /**
     * The deletion's question, as the Mac's alert asks it, and for a primary
     * that goes alone, its sheet's choice of the Sub-Space that keeps the group.
     */
    let {
        question,
        successors,
        onCancel,
        onDelete,
    }: {
        question: SettingsConfirmedCommit;
        successors: readonly SpaceDeletionSuccessor[];
        onCancel: () => void;
        onDelete: (intent: Intent) => void;
    } = $props();

    // The chosen Sub-Space while the group still has it, else its first, as the group changes under the sheet.
    let chosen = $state<string | null>(null);
    const selected = $derived(successors.find((candidate) => candidate.spaceId === chosen) ?? successors[0] ?? null);
</script>

<Sheet
    title={question.title}
    primary={question.confirmTitle}
    secondary="Cancel"
    warning={question.isDestructive}
    destructive={question.isDestructive}
    onPrimary={() => onDelete(selected ? selected.intent : question.intent)}
    onEscape={onCancel}
>
    <p class="sheet-message">{question.message}</p>
    {#if successors.length > 0}
        <select
            class="sheet-field sheet-choice"
            aria-label="New primary"
            data-testid="space-deletion-successor"
            value={selected?.spaceId ?? ""}
            onchange={(event) => (chosen = event.currentTarget.value)}
            data-autofocus
        >
            {#each successors as candidate (candidate.spaceId)}
                <option value={candidate.spaceId}>{candidate.name}</option>
            {/each}
        </select>
    {/if}
</Sheet>
