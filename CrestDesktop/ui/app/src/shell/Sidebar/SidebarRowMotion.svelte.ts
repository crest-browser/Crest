import { untrack } from "svelte";

import { motion } from "@crest/design";

import { Timed } from "../../animation/Timed";
import type { Session } from "../../Session";
import { SidebarLayout } from "../SidebarLayout";
import type { SidebarLift } from "./SidebarLift.svelte";
import { SidebarLiftGeometry } from "./SidebarLiftGeometry";
import type { WindowSidebar } from "./WindowSidebar.svelte";

/** The sidebar's row measurement and disclosure motion. */
export class SidebarRowMotion {
    // #region Variables

    private readonly sidebar: WindowSidebar;
    private readonly lift: SidebarLift;
    private disclosed: ReturnType<typeof SidebarLiftGeometry.layoutOf> | null;
    private last: ReturnType<typeof SidebarLiftGeometry.layoutOf> | null;

    // #endregion

    // #region Constructors

    /** Measures the window's sidebar as its published rows move. */
    public constructor(session: Session, sidebar: WindowSidebar, lift: SidebarLift) {
        this.sidebar = sidebar;
        this.lift = lift;
        this.disclosed = null;
        this.last = null;
        $effect(() => {
            void session.coreVersion;
            void sidebar.projection;
            untrack(() => this.update());
        });
    }

    // #endregion

    // #region Actions - Layout

    /** Describes the row's indent in its folder or split as a style attribute. */
    public static placement(depth: number, inSplit: boolean): string {
        return Object.entries(SidebarLayout.rowPlacement(depth, inSplit))
            .map(([name, value]) => `${name}: ${value}`)
            .join("; ");
    }

    /** Describes the surface of a folder at `depth` as a style attribute. */
    public static sectionPlacement(depth: number): string {
        return Object.entries(SidebarLayout.sectionPlacement(depth))
            .map(([name, value]) => `${name}: ${value}`)
            .join("; ");
    }

    /** Takes the before positions for disclosure, before asking the core. */
    public prepare(): void {
        this.disclosed = this.layout();
    }

    private layout(): ReturnType<typeof SidebarLiftGeometry.layoutOf> {
        const aside = this.sidebar.element;
        return SidebarLiftGeometry.layoutOf(aside?.querySelector(".space-page:not([aria-hidden])") ?? aside);
    }

    private update(): void {
        const now = this.layout();
        const before = this.disclosed ?? this.last;
        const timing = this.disclosed ? motion.disclosure : motion.dragSource;
        const changed = this.disclosed !== null || (this.last !== null && this.rowsChanged(this.last, now));
        this.disclosed = null;
        this.last = now;
        if (!before || !changed || this.lift.lift || Timed.reducesMotion()) return;
        const { duration, delay, css } = Timed.of(timing);
        for (const [element, to] of now) {
            const from = before.get(element);
            if (!from) {
                element.animate([{ opacity: 0 }, { opacity: 1 }], { duration, delay, easing: css });
                continue;
            }
            const dx = from.left - to.left;
            const dy = from.top - to.top;
            if (Math.abs(dx) < 0.5 && Math.abs(dy) < 0.5) continue;
            element.animate([{ transform: `translate(${dx}px, ${dy}px)` }, { transform: "translate(0px, 0px)" }], {
                duration,
                delay,
                easing: css,
                composite: "add",
            });
        }
    }

    private rowsChanged(before: ReadonlyMap<Element, unknown>, after: ReadonlyMap<Element, unknown>): boolean {
        if (before.size !== after.size) return true;
        for (const element of after.keys()) if (!before.has(element)) return true;
        return false;
    }

    // #endregion
}
