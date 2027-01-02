<script lang="ts">
    import { untrack } from "svelte";

    import { PromptLabel, type ShortcutQuestion } from "@crest/contracts";

    import KeyCaps from "../../keys/KeyCaps.svelte";
    import { ChromeButtonPress } from "../../shell/ChromeButtonPress";
    import { ShortcutQuestionFocus } from "./ShortcutQuestionFocus";
    import type { ShortcutsModel } from "./ShortcutsModel.svelte";

    /** Asks, over a row, what the person wants to do about the keys they pressed. */
    let { title, question, model }: { title: string; question: ShortcutQuestion; model: ShortcutsModel } = $props();

    const focus = new ShortcutQuestionFocus(untrack(() => model));
</script>

<div class="asked" role="group" aria-label={title} {@attach (asked) => focus.hold(asked)}>
    <span class="text">
        <span class="title">{title}</span>
        <span class="about">
            <KeyCaps caps={question.caps} compact />
            <span class="message" title={question.message}>{question.message}</span>
        </span>
    </span>
    <button
        type="button"
        class="settings-button"
        onclick={() => model.cancelQuestion()}
        {@attach ChromeButtonPress.surface}
    >
        {PromptLabel.cancel.text}
    </button>
    <button
        type="button"
        class="settings-button"
        onclick={() => model.answerQuestion()}
        {@attach ChromeButtonPress.surface}
    >
        {question.answerTitle}
    </button>
</div>

<style>
    .asked {
        display: flex;
        flex: 1;
        align-items: center;
        gap: var(--crest-space-small);
        min-width: 0;
    }

    .text {
        display: grid;
        flex: 1;
        min-width: 0;
    }

    .title,
    .message {
        overflow: hidden;
        text-overflow: ellipsis;
        white-space: nowrap;
    }

    .about {
        display: flex;
        align-items: center;
        gap: var(--crest-space-extraSmall);
        min-width: 0;
        min-height: var(--crest-layout-compact-key-cap-size);
        color: var(--settings-secondary);
        font: var(--crest-type-metadata);
    }

    .message {
        color: var(--settings-warning);
    }

    @container (max-width: 460px) {
        .asked {
            flex-wrap: wrap;
            padding-block: var(--crest-space-small);
        }

        .text {
            flex-basis: 100%;
        }

        .message {
            white-space: normal;
            overflow-wrap: anywhere;
        }
    }

    .settings-button {
        flex: none;
    }
</style>
