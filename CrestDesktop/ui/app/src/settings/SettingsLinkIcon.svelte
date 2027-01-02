<script lang="ts">
    import { SettingsItem } from "@crest/contracts";

    import github from "../../../../../CrestShared/Resources/AboutBrandIcons.xcassets/AboutGitHub.imageset/github.svg";
    import reddit from "../../../../../CrestShared/Resources/AboutBrandIcons.xcassets/AboutReddit.imageset/reddit.svg";

    /** The mark of the site a link of About opens, as the iPhone's BrowserAboutSettingsPane draws it; nothing for others. */
    let { item }: { item: SettingsItem } = $props();
</script>

{#if item === SettingsItem.shareFeedback}
    <img class="settings-link-icon" src={reddit} alt="" />
{:else if item === SettingsItem.reportIssue || item === SettingsItem.viewRoadmap}
    <!-- GitHub's mark takes the text's color, light or dark. -->
    <span class="settings-link-icon settings-link-mark" style:mask-image={`url("${github}")`} aria-hidden="true"></span>
{/if}
