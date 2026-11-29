import { motion as tokens, type Spring } from "@crest/design";

import { SidebarDressing } from "./SidebarDressing";
import { SidebarPresentation } from "./SidebarPresentation";

// #region Types

/** The sidebar and leading page edge, offset from their layout during a step. */
export interface SidebarOffsets {
    readonly x: number;
    readonly y: number;
    readonly page: number;
}

// #endregion

/** One leg of the Mac's sidebar drawer or card morph. */
export class SidebarMorphStep {
    // #region Static Variables

    /** A docked sidebar leaving the window beside its page. */
    public static readonly hideDrawer = new SidebarMorphStep(
        "hideDrawer",
        true,
        SidebarPresentation.docked,
        SidebarPresentation.collapsed,
        tokens.sidebarDrawer,
    );

    /** A hidden sidebar moving into its column beside the page. */
    public static readonly showDrawer = new SidebarMorphStep(
        "showDrawer",
        true,
        SidebarPresentation.docked,
        SidebarPresentation.docked,
        tokens.sidebarDrawer,
    );

    /** A sidebar put away while the pointer holds it, becoming a card. */
    public static readonly floatCard = new SidebarMorphStep(
        "floatCard",
        false,
        SidebarPresentation.floating,
        SidebarPresentation.floating,
        tokens.sidebarDrawer,
        SidebarDressing.arriving,
    );

    /** The second step of docking the card, into its column. */
    public static readonly dockAttachment = new SidebarMorphStep(
        "dockAttachment",
        false,
        SidebarPresentation.docked,
        SidebarPresentation.docked,
        tokens.sidebarDockAttachment,
        SidebarDressing.leaving,
    );

    /** The first step of docking the card, while the page moves beneath it. */
    public static readonly dockApproach = new SidebarMorphStep(
        "dockApproach",
        false,
        SidebarPresentation.floating,
        SidebarPresentation.docked,
        tokens.sidebarDockApproach,
        null,
        SidebarMorphStep.dockAttachment,
    );

    /** The steps that make up the sidebar's morphs. */
    public static readonly all = [
        SidebarMorphStep.hideDrawer,
        SidebarMorphStep.showDrawer,
        SidebarMorphStep.floatCard,
        SidebarMorphStep.dockAttachment,
        SidebarMorphStep.dockApproach,
    ] as const;

    // #endregion

    // #region Variables

    /** The step's stable name. */
    public readonly name: string;

    /** Whether the sidebar travels beside the page as a drawer. */
    public readonly isDrawer: boolean;

    /** The presentation used to lay out the elements during this step. */
    public readonly during: SidebarPresentation;

    /** The presentation to hand back after the step ends. */
    public readonly final: SidebarPresentation;

    /** The spring for this step at the standard sidebar speed. */
    public readonly spring: Spring;

    /** The card dressing that changes as this step starts. */
    public readonly dressing: SidebarDressing | null;

    /** The next step, if the morph hands off before seating. */
    public readonly next: SidebarMorphStep | null;

    /** Whether to round the page from its destination inward while the drawer docks. */
    public get docksDrawer(): boolean {
        return this.isDrawer && this.final.isDocked;
    }

    // #endregion

    // #region Constructors

    private constructor(
        name: string,
        isDrawer: boolean,
        during: SidebarPresentation,
        final: SidebarPresentation,
        spring: Spring,
        dressing: SidebarDressing | null = null,
        next: SidebarMorphStep | null = null,
    ) {
        this.name = name;
        this.isDrawer = isDrawer;
        this.during = during;
        this.final = final;
        this.spring = spring;
        this.dressing = dressing;
        this.next = next;
    }

    // #endregion

    // #region Actions - Placement

    /** Finds the step with this name. */
    public static named(name: string): SidebarMorphStep | undefined {
        return SidebarMorphStep.all.find((step) => step.name === name);
    }

    /** The change in inset placed before the first frame of a drawer move. */
    public insetChange(interrupted: boolean, wasDocked: boolean, windowInset: number, gap: number): number {
        if (!this.isDrawer || interrupted) return 0;
        return wasDocked ? windowInset - gap : gap - windowInset;
    }

    /** The final pose in the coordinates of the layout used while the step runs. */
    public offsets(reaches: number, trailing: number): SidebarOffsets {
        const pageWide = this.during.isDocked ? -reaches : 0;
        const pageBeside = this.during.isDocked ? 0 : reaches;
        if (this.isDrawer && this.final.isCollapsed) return { x: -trailing, y: 0, page: pageWide };
        return { x: 0, y: 0, page: this.final.isDocked ? pageBeside : pageWide };
    }

    // #endregion
}
