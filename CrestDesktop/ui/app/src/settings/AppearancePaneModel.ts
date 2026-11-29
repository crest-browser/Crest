import {
    AddressBarPlacement,
    AppearanceColor,
    type AppearanceMode,
    AppearanceNumber,
    AppearanceSwitch,
    type BrandColor,
    ChooseAddressBarPlacement,
    ChooseAppearanceMode,
    ChoosePinLayout,
    ChooseSelectedTabStyle,
    ChooseSidebarSpacing,
    ChooseSpaceIconDisplay,
    ChooseSpaceIconSizing,
    type DeviceAppearance,
    DeviceAppearanceStatics,
    type Intent,
    LookAndFeelGroup,
    type PinLayout,
    ResetLookAndFeelGroup,
    SelectedTabStyle,
    SetAppearanceColor,
    SetAppearanceNumber,
    SetAppearanceSwitch,
    type SidebarSpacing,
    SpaceIconDisplay,
    SpaceIconSizing,
} from "@crest/contracts";

import { WindowAppearance } from "../appearance/WindowAppearance.svelte";
import type { Session } from "../boot";

/**
 * Edits and resets the device appearance controls shown in `AppearancePane`,
 * sending the core's appearance intents through the session and matching the
 * Mac's `BrowserLookAndFeelSettingsPane` groups.
 */
export class AppearancePaneModel {
    // #region Variables

    private readonly session: Session;

    public get appearance(): DeviceAppearance {
        return this.session.appearance.current;
    }

    public get customAccentHex(): string | null {
        const accent = this.session.appearance.customAccent;
        return accent ? WindowAppearance.hexColor(accent) : null;
    }

    public get canResetAddressBar(): boolean {
        return (
            this.appearance.addressBarPlacement !== DeviceAppearanceStatics.default.addressBarPlacement ||
            this.appearance.address.animatesIntoCommandPalette !== AppearanceSwitch.animatesIntoCommandPalette.standard
        );
    }

    public get canResetSpaceIcons(): boolean {
        return this.appearance.shownSpaceIcons.showsDots;
    }

    public get canResetSpaceIconsMore(): boolean {
        return (
            !this.appearance.spaceIconSizing.fitsStrip ||
            this.appearance.spaceIconScale !== AppearanceNumber.spaceIconScale.standard
        );
    }

    public get canResetWindowPrimary(): boolean {
        return (
            this.appearance.sidebarOnRight !== AppearanceSwitch.sidebarOnRight.standard ||
            this.session.appearance.customAccent !== null ||
            this.appearance.mode !== DeviceAppearanceStatics.default.mode ||
            this.appearance.animatesSpacePages !== AppearanceSwitch.animatesSpacePages.standard ||
            this.appearance.sidebarRevealDelay !== AppearanceNumber.sidebarRevealDelay.standard ||
            this.appearance.sidebarSlideLength !== AppearanceNumber.sidebarSlideLength.standard ||
            this.appearance.revealsSidebarInFullScreen !== AppearanceSwitch.revealsSidebarInFullScreen.standard
        );
    }

    public get canResetWindowMore(): boolean {
        return (
            this.appearance.windowBorderWidth !== AppearanceNumber.windowBorderWidth.standard ||
            this.appearance.darkSpaceDimming !== AppearanceNumber.darkSpaceDimming.standard ||
            this.appearance.sidebarRevealWidth !== AppearanceNumber.sidebarRevealWidth.standard
        );
    }

    public get canResetTabsPrimary(): boolean {
        return (
            this.appearance.tabSize !== AppearanceNumber.tabSize.standard ||
            this.appearance.sidebarSpacing !== DeviceAppearanceStatics.default.sidebarSpacing ||
            this.appearance.pinLayout !== DeviceAppearanceStatics.default.pinLayout ||
            this.appearance.tabs.usesWebsitePinColor !== AppearanceSwitch.usesWebsitePinColor.standard ||
            this.appearance.tabs.dimsUnloadedTabs !== AppearanceSwitch.dimsUnloadedTabs.standard
        );
    }

    public get canResetTabsMore(): boolean {
        return (
            this.appearance.pinsFillRow !== AppearanceSwitch.pinsFillRow.standard ||
            !this.appearance.tabs.selectedTabStyle.liesOnPaper ||
            this.appearance.tabs.selectedTabOpacity !== AppearanceNumber.selectedTabOpacity.standard ||
            this.appearance.tabs.tintsSelectedPins !== AppearanceSwitch.tintsSelectedPins.standard
        );
    }

    public get canResetHoverPreviews(): boolean {
        return (
            this.appearance.previewsFoldersOnHover !== AppearanceSwitch.previewsFoldersOnHover.standard ||
            this.appearance.previewsTabsOnHover !== AppearanceSwitch.previewsTabsOnHover.standard
        );
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
    }

    // #endregion

    // #region Actions - Editing

    public chooseAddressBarPlacementName(name: string): void {
        const placement = AddressBarPlacement.named(name);
        if (placement) this.send(ChooseAddressBarPlacement({ placement }));
    }

    public chooseSpaceIconsName(name: string): void {
        const display = SpaceIconDisplay.named(name);
        if (display) this.send(ChooseSpaceIconDisplay({ display }));
    }

    public chooseSpaceIconSizing(fitsStrip: boolean): void {
        this.send(ChooseSpaceIconSizing({ sizing: fitsStrip ? SpaceIconSizing.automatic : SpaceIconSizing.manual }));
    }

    public chooseMode(mode: AppearanceMode): void {
        this.send(ChooseAppearanceMode({ mode }));
    }

    public chooseSidebarSpacing(spacing: SidebarSpacing): void {
        this.send(ChooseSidebarSpacing({ spacing }));
    }

    public choosePinLayout(layout: PinLayout): void {
        this.send(ChoosePinLayout({ layout }));
    }

    public chooseSelectedTabStyle(style: SelectedTabStyle): void {
        this.send(ChooseSelectedTabStyle({ style }));
    }

    public setSwitch(choice: AppearanceSwitch, isOn: boolean): void {
        this.send(SetAppearanceSwitch({ choice, isOn }));
    }

    /** Sets both tab and address colors together, as the Mac's Window group does, or clears them for null. */
    public setAccent(value: BrandColor | null): void {
        this.send(SetAppearanceColor({ color: AppearanceColor.tabColor, value }));
        this.send(SetAppearanceColor({ color: AppearanceColor.addressColor, value }));
    }

    public setAccentHex(hex: string): void {
        const parsed = WindowAppearance.parseHexColor(hex);
        if (parsed) this.setAccent(parsed);
    }

    // #endregion

    // #region Actions - Resets

    public resetAddressBar(): void {
        this.send(ResetLookAndFeelGroup({ group: LookAndFeelGroup.addressBar }));
        this.setSwitch(
            AppearanceSwitch.animatesIntoCommandPalette,
            AppearanceSwitch.animatesIntoCommandPalette.standard,
        );
    }

    public resetSpaceIcons(): void {
        this.send(ChooseSpaceIconDisplay({ display: SpaceIconDisplay.icons }));
    }

    public resetSpaceIconsMore(): void {
        this.send(ChooseSpaceIconSizing({ sizing: SpaceIconSizing.automatic }));
        this.resetNumber(AppearanceNumber.spaceIconScale);
    }

    public resetWindowPrimary(): void {
        this.setSwitch(AppearanceSwitch.sidebarOnRight, AppearanceSwitch.sidebarOnRight.standard);
        this.setAccent(null);
        this.chooseMode(DeviceAppearanceStatics.default.mode);
        this.setSwitch(AppearanceSwitch.animatesSpacePages, AppearanceSwitch.animatesSpacePages.standard);
        this.resetNumber(AppearanceNumber.sidebarRevealDelay);
        this.resetNumber(AppearanceNumber.sidebarSlideLength);
        this.setSwitch(
            AppearanceSwitch.revealsSidebarInFullScreen,
            AppearanceSwitch.revealsSidebarInFullScreen.standard,
        );
    }

    public resetWindowMore(): void {
        this.resetNumber(AppearanceNumber.windowBorderWidth);
        this.resetNumber(AppearanceNumber.darkSpaceDimming);
        this.resetNumber(AppearanceNumber.sidebarRevealWidth);
    }

    public resetTabsPrimary(): void {
        this.resetNumber(AppearanceNumber.tabSize);
        this.chooseSidebarSpacing(DeviceAppearanceStatics.default.sidebarSpacing);
        this.choosePinLayout(DeviceAppearanceStatics.default.pinLayout);
        this.setSwitch(AppearanceSwitch.usesWebsitePinColor, AppearanceSwitch.usesWebsitePinColor.standard);
        this.setSwitch(AppearanceSwitch.dimsUnloadedTabs, AppearanceSwitch.dimsUnloadedTabs.standard);
    }

    public resetTabsMore(): void {
        this.setSwitch(AppearanceSwitch.pinsFillRow, AppearanceSwitch.pinsFillRow.standard);
        this.chooseSelectedTabStyle(SelectedTabStyle.white);
        this.resetNumber(AppearanceNumber.selectedTabOpacity);
        this.setSwitch(AppearanceSwitch.tintsSelectedPins, AppearanceSwitch.tintsSelectedPins.standard);
    }

    public resetHoverPreviews(): void {
        this.send(ResetLookAndFeelGroup({ group: LookAndFeelGroup.hoverPreviews }));
    }

    private resetNumber(number: AppearanceNumber): void {
        this.send(SetAppearanceNumber({ number, value: number.standard }));
    }

    private send(intent: Intent): void {
        void this.session.core.send(intent).catch(() => undefined);
    }

    // #endregion
}
