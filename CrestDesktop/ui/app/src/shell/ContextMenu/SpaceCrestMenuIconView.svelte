<script lang="ts">
    import type { SpaceCrestMenuIcon } from "@crest/contracts";

    import { SpaceIdentityIcon } from "../../spaces/SpaceIdentity";

    /** A Space's row in a menu, under its crest, as the Mac's BrowserSpaceIdentityLabel. */
    let { icon }: { icon: SpaceCrestMenuIcon } = $props();
</script>

<SpaceIdentityIcon symbol={icon.symbol} branding={icon.branding} paint={icon.paint} size={16} />
