import { DesignTokens } from "./DesignTokens";
import { SpringMotion } from "./SpringMotion";

/** Formats Crest's design tokens as CSS custom properties for stylesheets. */
export class DesignStylesheet {
    // #region Static Variables

    public static readonly shared = new DesignStylesheet(DesignTokens.shared);

    // #endregion

    // #region Variables

    private readonly tokens: DesignTokens;

    // #endregion

    // #region Constructors

    /** Creates a stylesheet formatter reading from `tokens`. */
    public constructor(tokens: DesignTokens) {
        this.tokens = tokens;
    }

    // #endregion

    // #region Actions - Formatting

    /** Every token as a CSS custom property, for styles that do not read the values in script. */
    public variables(): Record<string, string> {
        const result: Record<string, string> = {};
        for (const [name, value] of Object.entries(this.tokens.radius)) {
            result[`--crest-radius-${name}`] = `${value}px`;
        }
        for (const [name, value] of Object.entries(this.tokens.spacing)) {
            result[`--crest-space-${name}`] = `${value}px`;
        }
        for (const [name, value] of Object.entries(this.tokens.brand)) {
            result[`--crest-${DesignStylesheet.kebab(name)}`] = `rgb(${value.join(" ")})`;
        }
        for (const [name, { light, dark }] of Object.entries(this.tokens.brandTheme)) {
            result[`--crest-${DesignStylesheet.kebab(name)}-light`] = `${light.join(" ")}`;
            result[`--crest-${DesignStylesheet.kebab(name)}-dark`] = `${dark.join(" ")}`;
        }
        result["--crest-font-system"] = this.tokens.typography.system;
        result["--crest-font-display"] = this.tokens.typography.display;
        result["--crest-font-display-weight"] = `${this.tokens.typography.displayWeight}`;
        // The floating sidebar's slides, which its stylesheet runs as transitions.
        for (const [name, spring] of [
            ["reveal", this.tokens.motion.sidebarReveal],
            ["retreat", this.tokens.motion.sidebarRetreat],
        ] as const) {
            const { duration, easing } = SpringMotion.easing(spring);
            result[`--crest-sidebar-${name}-duration`] = `${duration}ms`;
            result[`--crest-sidebar-${name}-easing`] = easing;
        }
        result["--crest-sidebar-dressing-in"] = `${this.tokens.motion.sidebarDrawer.visualDuration * 1000}ms`;
        result["--crest-sidebar-dressing-out"] = `${this.tokens.motion.sidebarDockAttachment.visualDuration * 1000}ms`;
        // Rows making room for a lift, which the stylesheet runs as transitions.
        const dragSource = SpringMotion.easing(this.tokens.motion.dragSource);
        result["--crest-drag-source-duration"] = `${dragSource.duration}ms`;
        result["--crest-drag-source-easing"] = dragSource.easing;
        result["--crest-opacity-hover"] = `${this.tokens.opacity.hover}`;
        result["--crest-opacity-selection"] = `${this.tokens.opacity.selection}`;
        result["--crest-opacity-border"] = `${this.tokens.opacity.border}`;
        return result;
    }

    private static kebab(name: string): string {
        return name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`);
    }

    // #endregion
}
