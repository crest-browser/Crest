<script lang="ts">
    import { glyphs } from "@crest/design";

    import ChromeButton from "./ChromeButton.svelte";
    import type { NavigationButtonsModel } from "./NavigationButtonsModel.svelte";
    import type { NavigationHistoryControl } from "./NavigationHistoryControl";
    import NavigationMenuButton from "./NavigationMenuButton.svelte";

    /** Back or Forward, whose history opens when right-clicked or held. */
    let {
        model,
        control,
        keysActHere = true,
    }: {
        model: NavigationButtonsModel;
        control: NavigationHistoryControl;
        /** Whether the window's keys act on the page the button steps. */
        keysActHere?: boolean;
    } = $props();
</script>

<NavigationMenuButton {model} {control}>
    <ChromeButton
        symbol={control.symbol}
        label={control.command.title}
        command={control.command}
        {keysActHere}
        disabled={!model.isAvailable(control)}
        className="navigation-button"
        role={glyphs.toolbar}
        size={23}
        onClick={() => model.navigate(control)}
    />
</NavigationMenuButton>
