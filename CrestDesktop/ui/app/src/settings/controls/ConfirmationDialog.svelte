<script lang="ts">
    import { AlertDialog } from "bits-ui";

    import { motion as tokens } from "@crest/design";

    import { presence } from "../../motion";
    import type { SettingsCommits } from "../SettingsCommits.svelte";
    import { ConfirmationDialogModel } from "./ConfirmationDialogModel.svelte";

    /**
     * The question a Settings row asks before it changes, as the Mac's alert
     * sheet asks it: the core's title and message above, Cancel and the core's
     * confirm button below, drawn as destructive where the core says so, over
     * a backdrop that fades in and out. It keeps the keyboard until answered
     * and gives it back where it was.
     */
    let { commits }: { commits: SettingsCommits } = $props();

    /** How the backdrop fades, Motion's own fade for opacity, as the other questions' backdrops do. */
    const fade = { duration: 0.3, ease: [0.25, 0.1, 0.35, 1] } as const;
    const dialog = new ConfirmationDialogModel();
</script>

<AlertDialog.Root bind:open={() => commits.isAsking, (open) => commits.setAsking(open)}>
    <AlertDialog.Overlay forceMount>
        {#snippet child({ props, open })}
            {#if open && commits.question}
                {@const question = commits.question}
                <div
                    {...props}
                    class="sheet-backdrop"
                    in:presence={{ pose: { opacity: 0 }, timing: fade }}
                    out:presence={{ pose: { opacity: 0 }, timing: fade }}
                >
                    <AlertDialog.Content
                        forceMount
                        preventScroll={false}
                        preventBodyPointerEvents={false}
                        onOpenAutoFocus={(event) => dialog.focusConfirm(event)}
                    >
                        {#snippet child({ props: content })}
                            <div
                                {...content}
                                class={["sheet", question.isDestructive && "warning", dialog.wraps && "wraps"]}
                                in:presence={{ pose: { opacity: 0, scale: 1.04 }, timing: tokens.floatingPane }}
                                out:presence={{ pose: { opacity: 0, scale: 0.98 }, timing: tokens.floatingPane }}
                            >
                                <div class="sheet-body" {@attach (body) => dialog.measure(body)}>
                                    <AlertDialog.Title class="sheet-title" level={2}>
                                        {question.title}
                                    </AlertDialog.Title>
                                    <AlertDialog.Description class="sheet-message">
                                        {question.message}
                                    </AlertDialog.Description>
                                </div>
                                <div class="sheet-actions">
                                    <AlertDialog.Cancel class="sheet-button">
                                        {ConfirmationDialogModel.cancelTitle}
                                    </AlertDialog.Cancel>
                                    <AlertDialog.Action
                                        class={["sheet-button primary", question.isDestructive && "destructive"]}
                                        bind:ref={dialog.confirmButton}
                                        onclick={() => commits.confirm()}
                                    >
                                        {question.confirmTitle}
                                    </AlertDialog.Action>
                                </div>
                            </div>
                        {/snippet}
                    </AlertDialog.Content>
                </div>
            {/if}
        {/snippet}
    </AlertDialog.Overlay>
</AlertDialog.Root>
