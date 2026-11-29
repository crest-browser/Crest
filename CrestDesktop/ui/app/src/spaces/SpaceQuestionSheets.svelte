<script lang="ts">
    import { presence } from "../motion";
    import DeletionSheet from "../settings/DeletionSheet.svelte";
    import { Sheet } from "../shell/prompts/PromptSheet";
    import type { SpaceQuestions } from "./SpaceQuestions.svelte";

    /**
     * The question the window asks about one of its Spaces (`SpaceQuestions`),
     * over its cards, its backdrop fading in as it comes and out as it goes:
     * the artwork's credits, a change to a Space's group, or a deletion.
     */
    let { questions }: { questions: SpaceQuestions } = $props();
</script>

{#if questions.showsCredits}
    <div
        class="sheet-backdrop"
        in:presence={{ pose: { opacity: 0 }, timing: questions.backdropFade }}
        out:presence={{ pose: { opacity: 0 }, timing: questions.backdropFade }}
    >
        <Sheet
            title="Artwork Credits"
            primary="Done"
            onPrimary={() => questions.closeCredits()}
            onEscape={() => questions.closeCredits()}
        >
            <div class="sheet-credits" data-testid="artwork-credits">{questions.credits}</div>
        </Sheet>
    </div>
{/if}
{#each questions.groupChange ? [questions.groupChange] : [] as change (change.spaceId)}
    <div
        class="sheet-backdrop"
        in:presence={{ pose: { opacity: 0 }, timing: questions.backdropFade }}
        out:presence={{ pose: { opacity: 0 }, timing: questions.backdropFade }}
    >
        <Sheet
            title={change.question.title}
            primary={change.question.confirmTitle}
            secondary="Cancel"
            destructive={change.question.isDestructive}
            onPrimary={() => questions.confirmGroupChange()}
            onEscape={() => questions.cancelGroupChange()}
        >
            <p class="sheet-message">{change.question.message}</p>
        </Sheet>
    </div>
{/each}
{#each questions.deletion ? [questions.deletion] : [] as shown (shown.spaceId)}
    <div
        class="sheet-backdrop"
        in:presence={{ pose: { opacity: 0 }, timing: questions.backdropFade }}
        out:presence={{ pose: { opacity: 0 }, timing: questions.backdropFade }}
    >
        <DeletionSheet
            question={shown.question}
            successors={shown.successors}
            onCancel={() => questions.cancelDeletion()}
            onDelete={(intent) => questions.delete(intent)}
        />
    </div>
{/each}
