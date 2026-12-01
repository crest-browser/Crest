<script lang="ts">
    import TitleBar from "../shell/TitleBar.svelte";
    import SymbolIcon from "../SymbolIcon.svelte";
    import type { SessionRecoveryModel } from "./SessionRecoveryModel.svelte";

    /**
     * What a launch whose core couldn't open its session shows, as the Mac's
     * `BrowserSessionRecoveryView` (`SessionRecoveryModel`), under the
     * window's own title bar.
     */
    let { recovery }: { recovery: SessionRecoveryModel } = $props();
</script>

<div class="session-recovery" data-testid="session-recovery">
    <TitleBar shell={recovery.shell} />
    <main class="content" inert={recovery.confirmsRestore}>
        <h1 class="title">
            <SymbolIcon name="externaldrive.badge.exclamationmark" size={22} strokeWidth={2} />
            <span>{recovery.title}</span>
        </h1>
        <p>{recovery.message}</p>
        <p>{recovery.recoveryNote}</p>
        {#if recovery.offersRestore}
            <button
                type="button"
                class="recovery-button"
                disabled={recovery.working}
                data-testid="session-recovery-restore"
                onclick={() => recovery.askToRestore()}
            >
                {recovery.restoreTitle}
            </button>
        {/if}
        {#if recovery.recoveryError}
            <p class="error">{recovery.recoveryError}</p>
        {/if}
        <button
            type="button"
            class="recovery-button prominent"
            disabled={recovery.working}
            data-testid="session-recovery-retry"
            onclick={() => recovery.retry()}
        >
            {recovery.retryTitle}
        </button>
        <button type="button" class="recovery-button" onclick={() => recovery.showSavedFiles()}>
            {recovery.showFilesTitle}
        </button>
    </main>
    {#if recovery.confirmsRestore}
        <div class="confirmation">
            <div class="sheet" role="alertdialog" aria-modal="true" aria-label={recovery.confirmTitle}>
                <div class="sheet-body">
                    <h2 class="sheet-title">{recovery.confirmTitle}</h2>
                    <p class="sheet-message">{recovery.confirmMessage}</p>
                </div>
                <div class="sheet-actions">
                    <button type="button" class="sheet-button" onclick={() => recovery.cancelRestore()}>
                        {recovery.cancelTitle}
                    </button>
                    <button type="button" class="sheet-button primary" onclick={() => void recovery.restore()}>
                        {recovery.restoreTitle}
                    </button>
                </div>
            </div>
        </div>
    {/if}
</div>

<style>
    .session-recovery {
        position: relative;
        height: 100%;
        display: flex;
        flex-direction: column;
        background: light-dark(rgb(var(--crest-canvas-light)), rgb(var(--crest-canvas-dark)));
        color: light-dark(var(--crest-ink), var(--crest-paper));
        font: 400 13px var(--crest-font-system);
    }

    .content {
        display: flex;
        flex-direction: column;
        align-items: flex-start;
        gap: var(--crest-space-medium);
        width: min(500px, 100%);
        box-sizing: border-box;
        margin: 0 auto;
        padding: 40px 24px;
        overflow: auto;
        -webkit-app-region: no-drag;
    }

    .title {
        display: flex;
        align-items: center;
        gap: var(--crest-space-small);
        margin: 0;
        font-size: 20px;
        font-weight: 700;
    }

    p {
        margin: 0;
        line-height: 1.45;
    }

    .error {
        color: light-dark(rgb(var(--crest-danger-light)), rgb(var(--crest-danger-dark)));
    }

    .recovery-button {
        height: 28px;
        padding: 0 14px;
        border-radius: 7px;
        background: color-mix(in srgb, currentColor 10%, transparent);
        color: inherit;
        font: inherit;
    }

    .recovery-button.prominent {
        background: light-dark(rgb(var(--crest-accent-light)), rgb(var(--crest-accent-dark)));
        color: rgb(255 255 255);
    }

    .recovery-button:hover:not(:disabled) {
        filter: brightness(1.12);
    }

    .recovery-button:active:not(:disabled) {
        filter: brightness(0.92);
    }

    .recovery-button:disabled {
        opacity: var(--crest-opacity-disabled, 0.4);
    }

    .confirmation {
        position: absolute;
        inset: 0;
        display: grid;
        place-items: center;
        -webkit-app-region: no-drag;
    }
</style>
