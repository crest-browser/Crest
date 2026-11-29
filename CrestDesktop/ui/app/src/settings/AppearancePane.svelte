<script lang="ts">
    import {
        AddressBarPlacement,
        AppearanceMode,
        AppearanceNumber,
        AppearanceSwitch,
        DeviceAppearanceStatics,
        LinkBehavior,
        PinLayout,
        SelectedTabStyle,
        SidebarSpacing,
        SpaceIconDisplay,
    } from "@crest/contracts";

    import { primaryColor } from "../branding";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { AppearancePaneModel } from "./AppearancePaneModel";
    import { Group, Picker, Row, Segmented, Switch, Toggle } from "./controls";
    import AppearanceSlider from "./controls/AppearanceSlider.svelte";
    import LayoutChoice from "./controls/LayoutChoice.svelte";
    import type { PaneProps } from "./panes.svelte";
    import { useLinkPreferences } from "./preferences.svelte";

    /** BrowserLookAndFeelSettingsPane, as far as Windows draws it: motion, previews on hover, and Super Copy. */
    let { session, shownSpace }: PaneProps = $props();

    const accentId = $props.id();
    const model = $derived(new AppearancePaneModel(session));
    const appearance = $derived(session.appearance.current);
    let showsMore = $state(false);
    const links = useLinkPreferences(() => session);
</script>

<Group title="Address bar" onReset={model.canResetAddressBar ? () => model.resetAddressBar() : null}>
    <LayoutChoice
        label="Address bar"
        value={appearance.addressBarPlacement.name}
        choices={AddressBarPlacement.all.map((placement) => ({ value: placement.name, label: placement.title }))}
        choose={(name) => model.chooseAddressBarPlacementName(name)}
    />
    <Toggle
        title="Animate into command palette"
        checked={appearance.address.animatesIntoCommandPalette}
        defaultValue={AppearanceSwitch.animatesIntoCommandPalette.standard}
        onChange={(isOn) => model.setSwitch(AppearanceSwitch.animatesIntoCommandPalette, isOn)}
    />
</Group>
<Group title="Space icons" onReset={model.canResetSpaceIcons ? () => model.resetSpaceIcons() : null}>
    <LayoutChoice
        label="Space icons"
        value={appearance.shownSpaceIcons.name}
        switcher
        choices={SpaceIconDisplay.all.map((display) => ({ value: display.name, label: display.title }))}
        choose={(name) => model.chooseSpaceIconsName(name)}
    />
</Group>
<Group title="Window" onReset={model.canResetWindowPrimary ? () => model.resetWindowPrimary() : null}>
    <Toggle
        title="Sidebar on right"
        checked={appearance.sidebarOnRight}
        defaultValue={AppearanceSwitch.sidebarOnRight.standard}
        onChange={(isOn) => model.setSwitch(AppearanceSwitch.sidebarOnRight, isOn)}
    />
    <Row
        title="Follow Space accent"
        htmlFor={accentId}
        onReset={model.customAccentHex ? () => model.setAccent(null) : null}
    >
        {#if model.customAccentHex}
            <input
                class="settings-accent-color"
                type="color"
                aria-label="Custom accent"
                value={model.customAccentHex}
                oninput={(event) => model.setAccentHex(event.currentTarget.value)}
            />
        {/if}
        <Switch
            id={accentId}
            checked={!model.customAccentHex}
            onChange={(follows) => model.setAccent(follows ? null : primaryColor(shownSpace.settings.look))}
        />
    </Row>
    <Row
        title="Appearance"
        onReset={appearance.mode === DeviceAppearanceStatics.default.mode
            ? null
            : () => model.chooseMode(DeviceAppearanceStatics.default.mode)}
    >
        <Segmented
            label="Appearance"
            value={appearance.mode}
            choices={AppearanceMode.all.map((mode) => ({ value: mode, label: mode.title }))}
            onChange={(mode) => model.chooseMode(mode)}
        />
    </Row>
    <Toggle
        title="Animate pages when switching Spaces"
        checked={appearance.animatesSpacePages}
        defaultValue={AppearanceSwitch.animatesSpacePages.standard}
        onChange={(isOn) => model.setSwitch(AppearanceSwitch.animatesSpacePages, isOn)}
    />
    <AppearanceSlider
        {session}
        title="Sidebar hover delay"
        id="sidebar-reveal-delay"
        number={AppearanceNumber.sidebarRevealDelay}
        value={appearance.sidebarRevealDelay}
        unit=" ms"
        zero="Instant"
    />
    <AppearanceSlider
        {session}
        title="Sidebar slide time"
        id="sidebar-slide-time"
        number={AppearanceNumber.sidebarSlideLength}
        value={appearance.sidebarSlideLength}
        unit=" ms"
        zero="Snap"
    />
    <Toggle
        title="Show sidebar on hover in full screen"
        checked={appearance.revealsSidebarInFullScreen}
        defaultValue={AppearanceSwitch.revealsSidebarInFullScreen.standard}
        onChange={(isOn) => model.setSwitch(AppearanceSwitch.revealsSidebarInFullScreen, isOn)}
    />
</Group>
<Group title="Tabs" onReset={model.canResetTabsPrimary ? () => model.resetTabsPrimary() : null}>
    <AppearanceSlider
        {session}
        title="Tab size"
        id="tab-scale"
        number={AppearanceNumber.tabSize}
        value={appearance.tabSize}
        unit="%"
        multiplier={100}
        labels={{ 60: "Thin", 80: "Compact", 100: "Default", 120: "Comfortable", 140: "Large" }}
    />
    <Row
        title="Spacing"
        onReset={appearance.sidebarSpacing === DeviceAppearanceStatics.default.sidebarSpacing
            ? null
            : () => model.chooseSidebarSpacing(DeviceAppearanceStatics.default.sidebarSpacing)}
    >
        <Segmented
            label="Spacing"
            value={appearance.sidebarSpacing}
            choices={SidebarSpacing.all.map((spacing) => ({ value: spacing, label: spacing.title }))}
            onChange={(spacing) => model.chooseSidebarSpacing(spacing)}
        />
    </Row>
    <Picker
        title="Pin layout"
        value={appearance.pinLayout}
        defaultValue={PinLayout.balanced}
        choices={PinLayout.all.map((layout) => ({ value: layout, label: layout.title }))}
        onChange={(layout) => model.choosePinLayout(layout)}
    />
    <Toggle
        title="Website colors for pins"
        checked={appearance.tabs.usesWebsitePinColor}
        defaultValue={AppearanceSwitch.usesWebsitePinColor.standard}
        onChange={(isOn) => model.setSwitch(AppearanceSwitch.usesWebsitePinColor, isOn)}
    />
    <Toggle
        title="Dim unloaded tabs"
        checked={appearance.tabs.dimsUnloadedTabs}
        defaultValue={AppearanceSwitch.dimsUnloadedTabs.standard}
        onChange={(isOn) => model.setSwitch(AppearanceSwitch.dimsUnloadedTabs, isOn)}
    />
</Group>
<Group
    title="Address field"
    footer="With Super Copy, copying or sharing a link leaves out its trackers, using AdGuard's URL Tracking filter. Copying the selected address keeps everything."
>
    <Toggle
        title="Super Copy"
        checked={links.current?.cleansCopiedLinks ?? true}
        defaultValue
        disabled={!links.current}
        onChange={(on) => links.setBehavior(LinkBehavior.cleansCopiedLinks, on)}
    />
</Group>
<Group
    title="Preview hover"
    onReset={model.canResetHoverPreviews ? () => model.resetHoverPreviews() : null}
    footer="Applies to every Space on this device. Doesn’t sync."
>
    <Toggle
        title="Folders"
        checked={appearance.previewsFoldersOnHover}
        defaultValue={AppearanceSwitch.previewsFoldersOnHover.standard}
        onChange={(isOn) => model.setSwitch(AppearanceSwitch.previewsFoldersOnHover, isOn)}
    />
    <Toggle
        title="Tabs"
        checked={appearance.previewsTabsOnHover}
        defaultValue={AppearanceSwitch.previewsTabsOnHover.standard}
        onChange={(isOn) => model.setSwitch(AppearanceSwitch.previewsTabsOnHover, isOn)}
    />
</Group>

<button
    type="button"
    class="settings-card forge-more"
    aria-expanded={showsMore}
    onclick={() => (showsMore = !showsMore)}
>
    <span>More Customization</span>
    <SymbolIcon name="chevron.right" size={11} strokeWidth={2.5} />
</button>
{#if showsMore}
    {#if !appearance.shownSpaceIcons.showsDots}
        <Group title="Space icons" onReset={model.canResetSpaceIconsMore ? () => model.resetSpaceIconsMore() : null}>
            <Toggle
                title="Fit Space icons to sidebar"
                checked={appearance.spaceIconSizing.fitsStrip}
                defaultValue
                onChange={(fits) => model.chooseSpaceIconSizing(fits)}
            />
            <AppearanceSlider
                {session}
                title="Space icon size"
                id="space-icon-size"
                number={AppearanceNumber.spaceIconScale}
                value={appearance.spaceIconScale}
                unit="%"
                multiplier={100}
                disabled={appearance.spaceIconSizing.fitsStrip}
            />
        </Group>
    {/if}
    <Group title="Window" onReset={model.canResetWindowMore ? () => model.resetWindowMore() : null}>
        <AppearanceSlider
            {session}
            title="Window border"
            id="window-border-width"
            number={AppearanceNumber.windowBorderWidth}
            value={appearance.windowBorderWidth}
            unit=" pt"
            zero="Borderless"
        />
        <AppearanceSlider
            {session}
            title="Dim Space colors in dark"
            id="dark-space-dimming"
            number={AppearanceNumber.darkSpaceDimming}
            value={appearance.darkSpaceDimming}
            unit="%"
            multiplier={100}
            labels={{ 0: "Off", 100: "Full" }}
        />
        <AppearanceSlider
            {session}
            title="Sidebar hover area"
            id="sidebar-reveal-width"
            number={AppearanceNumber.sidebarRevealWidth}
            value={appearance.sidebarRevealWidth}
            unit=" pt"
        />
    </Group>
    <Group title="Tabs" onReset={model.canResetTabsMore ? () => model.resetTabsMore() : null}>
        <Toggle
            title="Stretch pins to fill the row"
            checked={appearance.pinsFillRow}
            defaultValue={AppearanceSwitch.pinsFillRow.standard}
            onChange={(isOn) => model.setSwitch(AppearanceSwitch.pinsFillRow, isOn)}
        />
        <Row
            title="Selected tab"
            onReset={appearance.tabs.selectedTabStyle.liesOnPaper
                ? null
                : () => model.chooseSelectedTabStyle(SelectedTabStyle.white)}
        >
            <Segmented
                label="Selected tab"
                value={appearance.tabs.selectedTabStyle}
                choices={SelectedTabStyle.all.map((style) => ({ value: style, label: style.title }))}
                onChange={(style) => model.chooseSelectedTabStyle(style)}
            />
        </Row>
        <AppearanceSlider
            {session}
            title="Selected tab opacity"
            id="selected-tab-opacity"
            number={AppearanceNumber.selectedTabOpacity}
            value={appearance.tabs.selectedTabOpacity}
            unit="%"
            multiplier={100}
            labels={{ 100: "Opaque" }}
            disabled={!appearance.tabs.selectedTabStyle.liesOnPaper}
        />
        <Toggle
            title="Tint selected pins"
            checked={appearance.tabs.tintsSelectedPins}
            defaultValue={AppearanceSwitch.tintsSelectedPins.standard}
            disabled={!appearance.tabs.selectedTabStyle.liesOnPaper}
            onChange={(isOn) => model.setSwitch(AppearanceSwitch.tintsSelectedPins, isOn)}
        />
    </Group>
{/if}
