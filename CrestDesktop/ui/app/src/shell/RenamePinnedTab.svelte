<script lang="ts">
    import { untrack } from "svelte";

    import { RenameTab, type TabState } from "@crest/contracts";

    import type { Session } from "../boot";
    import { QuietIntent } from "../core/QuietIntent";
    import { Sheet } from "./prompts/PromptSheet";

    /** A pinned tile has no room for a field, so its rename asks in a dialog, as the Mac's does. */
    let {
        session,
        spaceId,
        tab,
        onDone,
    }: {
        session: Session;
        spaceId: string;
        tab: TabState;
        onDone: () => void;
    } = $props();

    let title = $state(untrack(() => tab.displayTitle));
</script>

<Sheet
    title="Rename Tab"
    primary="Rename"
    secondary="Cancel"
    onPrimary={() => {
        void QuietIntent.send(session, RenameTab({ workspaceId: session.workspaceId, spaceId, tabId: tab.id, title }));
        onDone();
    }}
    onEscape={onDone}
>
    <input
        class="sheet-field"
        placeholder="Tab Name"
        aria-label="Tab Name"
        bind:value={title}
        onfocusin={(event) => event.currentTarget.select()}
        data-autofocus="true"
    />
</Sheet>
