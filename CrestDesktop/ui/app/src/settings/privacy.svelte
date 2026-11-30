<script lang="ts" module>
    import type { SpaceState } from "@crest/contracts";

    /** The group `space` belongs to, as the Mac's BrowserStore finds it: its primary, then every Space that stays in it. */
    export function groupOf(space: SpaceState, spaces: readonly SpaceState[]) {
        const primary = spaces.find((candidate) => candidate.id === space.membership?.primaryId) ?? space;
        const members = spaces.filter(
            (candidate) => candidate.id === primary.id || candidate.membership?.primaryId === primary.id,
        );
        return { primary, members };
    }
</script>
