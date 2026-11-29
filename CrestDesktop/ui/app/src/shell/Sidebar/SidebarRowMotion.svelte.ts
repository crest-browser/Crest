import { untrack } from "svelte";

import { motion } from "@crest/design";

import type { Session } from "../../boot";
import { reducesMotion, timed } from "../../motion";
import { useCoreVersion } from "../../use-core";
import { layoutOf, type useSidebarLift } from "../sidebar-drag.svelte";
import { rowPlacement } from "../sidebar-layout";
import type { WindowSidebar } from "./WindowSidebar.svelte";

/** The sidebar's row measurement and disclosure motion. */
export class SidebarRowMotion {
    // #region Variables

    private readonly sidebar: WindowSidebar;
    private readonly lift: ReturnType<typeof useSidebarLift>;
    private disclosed: ReturnType<typeof layoutOf> | null;
    private last: ReturnType<typeof layoutOf> | null;

    // #endregion

    // #region Constructors

    /** Measures the window's sidebar as its published rows move. */
    public constructor(session: Session, sidebar: WindowSidebar, lift: ReturnType<typeof useSidebarLift>) {
        this.sidebar = sidebar;
        this.lift = lift;
        this.disclosed = null;
        this.last = null;
        $effect(() => {
            useCoreVersion(session);
            void sidebar.projection;
            untrack(() => this.update());
        });
    }

    // #endregion

    // #region Actions - Layout

    /** Describes the row's indent in its folder or split as a style attribute. */
    public static placement(depth: number, inSplit: boolean): string {
        return Object.entries(rowPlacement(depth, inSplit))
            .map(([name, value]) => `${name}: ${value}`)
            .join("; ");
    }

    /** Takes the before positions for disclosure, before asking the core. */
    public prepare(): void {
        this.disclosed = this.layout();
    }

    private layout(): ReturnType<typeof layoutOf> {
        const aside = this.sidebar.element;
        return layoutOf(aside?.querySelector(".space-page:not([aria-hidden])") ?? aside);
    }

    private update(): void {
        const now = this.layout();
        const before = this.disclosed ?? this.last;
        const timing = this.disclosed ? motion.disclosure : motion.dragSource;
        const changed = this.disclosed !== null || (this.last !== null && this.rowsChanged(this.last, now));
        this.disclosed = null;
        this.last = now;
        if (!before || !changed || this.lift.lift || reducesMotion()) return;
        const { duration, delay, css } = timed(timing);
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
