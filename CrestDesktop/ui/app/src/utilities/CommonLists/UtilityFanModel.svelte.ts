import { untrack } from "svelte";

import { type BrandColor, type SpaceTextTone, UtilityLabel, UtilitySurface } from "@crest/contracts";
import { entranceScale, motion as tokens } from "@crest/design";

import type { Pose, Timing } from "../../animation/MotionTypes";
import { Timed } from "../../animation/Timed";
import { BrandColorStyle } from "../../appearance/BrandColorStyle";
import type { UtilityPresentation } from "../UtilityPresentation.svelte";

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
 * The sidebar's utility fan, matching the Mac's `BrowserUtilityFanControl` and
 * `BrowserUtilityFanDestinationButton`: where each list's button stands beside
 * the Common Lists button and how it comes and goes, and how each says which
 * list is open and how many downloads there are.
 */
export class UtilityFanModel {
    // #region Static Variables

    /** CrestLayout.glassIconButtonDiameter. */
    public static readonly buttonSize = 44;

    private static readonly buttonSpacing = 64;
    private static readonly horizontalGap = 30;
    private static readonly revealStepDelay = 0.045;
    private static readonly zeroGeometry: FanGeometry = { origin: { x: 0, y: 0 }, x: 0, y: 0 };

    // #endregion

    // #region Variables

    private readonly presentation: UtilityPresentation;
    private geometry = $state.raw<FanGeometry | null>(null);

    public get isExpanded(): boolean {
        return this.presentation.isExpanded;
    }

    public get surfaces(): readonly UtilitySurface[] {
        return this.presentation.isExpanded && this.geometry !== null ? UtilitySurface.all : [];
    }

    public get badgeCount(): number {
        return this.presentation.badge?.displayedCount ?? 0;
    }

    public get badgeUsesDangerTint(): boolean {
        return this.presentation.badge?.usesDangerTint ?? false;
    }

    public get badgeProgress(): number | null {
        return this.presentation.badge?.progress ?? null;
    }

    public get badgeColor(): BrandColor {
        return this.presentation.badgeColor;
    }

    public get badgeTone(): SpaceTextTone {
        return this.presentation.badgeTone;
    }

    // #endregion

    // #region Constructors

    public constructor(presentation: UtilityPresentation) {
        this.presentation = presentation;
        $effect(() => this.trackGeometry());
    }

    // #endregion

    // #region Actions - Layout

    public isSelected(surface: UtilitySurface): boolean {
        return this.presentation.surface === surface;
    }

    public backgroundStyle(surface: UtilitySurface): string | undefined {
        return this.isSelected(surface) ? BrandColorStyle.css(this.presentation.badgeColor) : undefined;
    }

    public transformStyle(index: number): string {
        const { at } = this.place(index);
        const half = UtilityFanModel.buttonSize / 2;
        return `translate(${at.x - half}px, ${at.y - half}px)`;
    }

    public transitionCss(index: number): string {
        return Timed.transitionStyle("transform", this.revealTiming(index));
    }

    public enterTransition(index: number): FanTransition {
        return {
            pose: { ...this.place(index).fromTrigger, scale: entranceScale, opacity: 0 },
            timing: this.revealTiming(index),
        };
    }

    public exitTransition(index: number): FanTransition {
        if (Timed.reducesMotion()) return { pose: { opacity: 0 }, timing: { duration: 0 } };
        return {
            pose: { ...this.place(index).fromTrigger, scale: entranceScale, opacity: 0 },
            timing: tokens.dismissal,
        };
    }

    public symbolFor(surface: UtilitySurface): string {
        if (surface !== UtilitySurface.downloads) return surface.symbol;
        return this.presentation.badge?.fanSymbol ?? surface.symbol;
    }

    public strokeWidthFor(surface: UtilitySurface): number {
        return this.isSelected(surface) ? 2.25 : 1.75;
    }

    public ariaDescriptionFor(surface: UtilitySurface): string {
        if (this.isSelected(surface)) return UtilityLabel.selected.text;
        if (surface === UtilitySurface.downloads) {
            return this.presentation.badge?.downloadsCountLabel ?? UtilityLabel.notSelected.text;
        }
        return UtilityLabel.notSelected.text;
    }

    public showsBadgeFor(surface: UtilitySurface): boolean {
        return surface === UtilitySurface.downloads && (this.presentation.badge?.newCount ?? 0) > 0;
    }

    private trackGeometry(): (() => void) | undefined {
        const open = this.presentation.isExpanded;
        const trigger = this.presentation.triggerButton;
        if (!open) return undefined;
        // Measured from the button's centre and its own width, which its press scale leaves alone, since a
        // list opens once the core has answered for it, while the button may still be springing back.
        const measure = (): void => {
            const button = trigger?.getBoundingClientRect();
            if (!trigger || !button) return;
            const centre = { x: button.left + button.width / 2, y: button.top + button.height / 2 };
            this.geometry = {
                origin: centre,
                x: centre.x + trigger.offsetWidth / 2 + UtilityFanModel.buttonSize / 2 + UtilityFanModel.horizontalGap,
                y: window.innerHeight / 2,
            };
        };
        untrack(measure);
        window.addEventListener("resize", measure);
        return () => window.removeEventListener("resize", measure);
    }

    private place(index: number): FanPlacement {
        const shown = this.geometry ?? UtilityFanModel.zeroGeometry;
        const at = { x: shown.x, y: shown.y + (index - 1) * UtilityFanModel.buttonSpacing };
        return { at, fromTrigger: { x: shown.origin.x - at.x, y: shown.origin.y - at.y } };
    }

    private revealTiming(index: number): Timing {
        if (Timed.reducesMotion()) return { duration: 0 };
        return { ...tokens.utilityFanReveal, delay: index * UtilityFanModel.revealStepDelay };
    }

    // #endregion
}
