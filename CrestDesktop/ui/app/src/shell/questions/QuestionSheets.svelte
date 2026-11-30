<script lang="ts">
    import { Presence } from "../../animation/Presence";
    import type { WindowQuestions } from "./WindowQuestions.svelte";

    /**
     * The window's question sheet (`WindowQuestions`), over its cards: the
     * question asked, drawn by the view it names, on a backdrop that fades in
     * as it comes and out as it goes, as the Space questions' did. A question
     * asked in place of another takes its own backdrop; one the core words
     * again keeps its sheet.
     */
    let { questions }: { questions: WindowQuestions } = $props();

    /** Motion's own fade for opacity, which every question's backdrop came and went on. */
    const fade = { duration: 0.3, ease: [0.25, 0.1, 0.35, 1] } as const;
</script>

{#each questions.view ? [questions.view] : [] as view (view.key)}
    <div
        class="sheet-backdrop"
        in:Presence.transition={{ pose: { opacity: 0 }, timing: fade }}
        out:Presence.transition={{ pose: { opacity: 0 }, timing: fade }}
    >
        <view.component {...view.props} />
    </div>
{/each}
