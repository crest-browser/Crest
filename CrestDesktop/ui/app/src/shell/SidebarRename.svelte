<script lang="ts">
    import { untrack } from "svelte";

    import { Sheet } from "./prompts/PromptSheet";
    import type { SidebarDialog } from "./Sidebar/WindowSidebar.svelte";
    import { SidebarRenameModel } from "./SidebarRenameModel.svelte";

    /** Renames what has no room for a field of its own, a pinned tile or a rail's icon, in a dialog. */
    let {
        dialog,
        onDone,
    }: {
        dialog: SidebarDialog;
        onDone: () => void;
    } = $props();

    const model = new SidebarRenameModel(
        untrack(() => dialog),
        {
            done() {
                onDone();
            },
        },
    );
</script>

<Sheet
    title={model.heading}
    primary={model.confirmLabel}
    secondary={model.cancelLabel}
    onPrimary={() => model.commit()}
    onEscape={() => model.cancel()}
>
    <input
        class="sheet-field"
        placeholder={model.fieldLabel}
        aria-label={model.fieldLabel}
        bind:value={model.title}
        onfocusin={(event) => event.currentTarget.select()}
        data-autofocus="true"
    />
</Sheet>
