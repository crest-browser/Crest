import { untrack } from "svelte";

import { type BrandColor, type DownloadBadgeState, DownloadBadgeStateTexts, UtilitySurface } from "@crest/contracts";
import { entranceScale, motion as tokens } from "@crest/design";

import { css } from "../../branding";
import { type Pose, reducesMotion, type Timing, transitionStyle } from "../../motion";

// #region Types

interface FanGeometry {
    readonly origin: { readonly x: number; readonly y: number };
    readonly x: number;
    readonly y: number;
}

interface FanPlacement {
    readonly at: { readonly x: number; readonly y: number };
    readonly fromTrigger: { readonly x: number; readonly y: number };
}

interface FanTransition {
    readonly pose: Pose;
    readonly timing: Timing;
}

// #endregion

/**
 * Computes fan geometry, motion and destination presentation for the sidebar's
 * utility fan, matching the Mac's `BrowserUtilityFanControl` and
 * `BrowserUtilityFanDestinationButton`.
 */
export class UtilityFanController {
    // #region Static Variables

    /** CrestLayout.glassIconButtonDiameter. */
    public static readonly buttonSize = 44;

    private static readonly buttonSpacing = 64;
    private static readonly horizontalGap = 30;
    private static readonly revealStepDelay = 0.045;
    private static readonly zeroGeometry: FanGeometry = { origin: { x: 0, y: 0 }, x: 0, y: 0 };

    // #endregion

    // #region Variables

    private readonly isExpanded: () => boolean;
    private readonly readTrigger: () => HTMLButtonElement | null;
    private readonly readSelected: () => UtilitySurface | null;
    private readonly readBadgeColor: () => BrandColor;
    private readonly readBadge: () => DownloadBadgeState | null;
    private geometry = $state.raw<FanGeometry | null>(null);

    public get surfaces(): readonly UtilitySurface[] {
        return this.isExpanded() && this.geometry !== null ? UtilitySurface.all : [];
    }

    public get badgeCount(): number {
        return this.readBadge()?.displayedCount ?? 0;
    }

    public get badgeUsesDangerTint(): boolean {
        return this.readBadge()?.usesDangerTint ?? false;
    }

    public get badgeProgress(): number | null {
        return this.readBadge()?.progress ?? null;
    }

    // #endregion

    // #region Constructors

    public constructor(
        isExpanded: () => boolean,
        readTrigger: () => HTMLButtonElement | null,
        readSelected: () => UtilitySurface | null,
        readBadgeColor: () => BrandColor,
        readBadge: () => DownloadBadgeState | null,
    ) {
        this.isExpanded = isExpanded;
        this.readTrigger = readTrigger;
        this.readSelected = readSelected;
        this.readBadgeColor = readBadgeColor;
        this.readBadge = readBadge;
        $effect(() => this.trackGeometry());
    }

    // #endregion

    // #region Actions - Layout

    public isSelected(surface: UtilitySurface): boolean {
        return this.readSelected() === surface;
    }

    public backgroundStyle(surface: UtilitySurface): string | undefined {
        return this.isSelected(surface) ? css(this.readBadgeColor()) : undefined;
    }

    public transformStyle(index: number): string {
        const { at } = this.place(index);
        const half = UtilityFanController.buttonSize / 2;
        return `translate(${at.x - half}px, ${at.y - half}px)`;
    }

    public transitionCss(index: number): string {
        return transitionStyle("transform", this.revealTiming(index));
    }

    public enterTransition(index: number): FanTransition {
        return {
            pose: { ...this.place(index).fromTrigger, scale: entranceScale, opacity: 0 },
            timing: this.revealTiming(index),
        };
    }

    public exitTransition(index: number): FanTransition {
        if (reducesMotion()) return { pose: { opacity: 0 }, timing: { duration: 0 } };
        return {
            pose: { ...this.place(index).fromTrigger, scale: entranceScale, opacity: 0 },
            timing: tokens.dismissal,
        };
    }

    public symbolFor(surface: UtilitySurface): string {
        if (surface !== UtilitySurface.downloads) return surface.symbol;
        return this.readBadge()?.fanSymbol ?? surface.symbol;
    }

    public strokeWidthFor(surface: UtilitySurface): number {
        return this.isSelected(surface) ? 2.25 : 1.75;
    }

    public ariaDescriptionFor(surface: UtilitySurface): string {
        if (this.isSelected(surface)) return DownloadBadgeStateTexts.selectedLabel.text;
        if (surface === UtilitySurface.downloads) {
            return this.readBadge()?.downloadsCountLabel ?? DownloadBadgeStateTexts.notSelectedLabel.text;
        }
        return DownloadBadgeStateTexts.notSelectedLabel.text;
    }

    public showsBadgeFor(surface: UtilitySurface): boolean {
        return surface === UtilitySurface.downloads && (this.readBadge()?.newCount ?? 0) > 0;
    }

    private trackGeometry(): (() => void) | undefined {
        const open = this.isExpanded();
        const trigger = this.readTrigger();
        if (!open) return undefined;
        const measure = (): void => {
            const button = trigger?.getBoundingClientRect();
            if (!button) return;
            this.geometry = {
                origin: { x: button.left + button.width / 2, y: button.top + button.height / 2 },
                x: button.right + UtilityFanController.buttonSize / 2 + UtilityFanController.horizontalGap,
                y: window.innerHeight / 2,
            };
        };
        untrack(measure);
        window.addEventListener("resize", measure);
        return () => window.removeEventListener("resize", measure);
    }

    private place(index: number): FanPlacement {
        const shown = this.geometry ?? UtilityFanController.zeroGeometry;
        const at = { x: shown.x, y: shown.y + (index - 1) * UtilityFanController.buttonSpacing };
        return { at, fromTrigger: { x: shown.origin.x - at.x, y: shown.origin.y - at.y } };
    }

    private revealTiming(index: number): Timing {
        if (reducesMotion()) return { duration: 0 };
        return { ...tokens.utilityFanReveal, delay: index * UtilityFanController.revealStepDelay };
    }

    // #endregion
}
