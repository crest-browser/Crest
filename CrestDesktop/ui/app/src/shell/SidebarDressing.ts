import { motion as tokens, type Spring } from "@crest/design";

/** The shadow and sheen arriving or leaving as a sidebar card morphs. */
export class SidebarDressing {
    // #region Static Variables

    /** The docked sidebar taking its floating card dressing. */
    public static readonly arriving = new SidebarDressing("in", tokens.sidebarDrawer);

    /** The card giving up its dressing when it goes into the dock. */
    public static readonly leaving = new SidebarDressing("out", tokens.sidebarDockAttachment);

    /** Both directions the card can take. */
    public static readonly all = [SidebarDressing.arriving, SidebarDressing.leaving] as const;

    // #endregion

    // #region Variables

    /** The direction used by the stylesheet. */
    public readonly name: string;

    /** The class segment that starts the dressing transition. */
    public readonly cssClass: string;

    private readonly spring: Spring;

    // #endregion

    // #region Constructors

    private constructor(name: string, spring: Spring) {
        this.name = name;
        this.cssClass = ` dressing-${name}`;
        this.spring = spring;
    }

    // #endregion

    // #region Actions - Timing

    /** Finds the dressing by its stylesheet name. */
    public static named(name: string): SidebarDressing | undefined {
        return SidebarDressing.all.find((direction) => direction.name === name);
    }

    /** How long the dressing stays active at the window's motion scale. */
    public duration(motionFactor: number): number {
        return this.spring.visualDuration * 1000 * motionFactor;
    }

    // #endregion
}
