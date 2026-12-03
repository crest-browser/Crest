import type { Attachment } from "svelte/attachments";

import {
    type SettingsCommit,
    type SettingsDestination,
    type SettingsItem,
    type SettingsPageSection,
    type SettingsRow,
    SettingsRowMenu,
    type SettingsSection,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";
import { motion } from "@crest/design";

import { Timed } from "../animation/Timed";
import type { Session } from "../Session";
import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import type { MenuPoint } from "../shell/ContextMenu/MenuLayer.svelte";
import type { SettingsPageNavigator } from "./SettingsNavigation.svelte";
import type { SettingsPageModel, SettingsPageQuestion } from "./SettingsPageModel.svelte";
import { SettingsResetLine } from "./SettingsResetLine";

/**
 * What a settings link (`crest://preferences/…`) is to a page the core
 * describes, as the Mac's `BrowserSettingsTargetScroll` and the Copy Link of
 * `BrowserSettingsControlView`: the page scrolls a link's row to its centre,
 * or its section to the top where it names no row there, points the row out
 * for a moment, and lets the link's target go; and each row's menu offers
 * the core's Copy Link (`SettingsRowMenu`) beside the row's reset.
 */
export class SettingsPageLinks {
    // #region Static Variables

    /** How long the target row stays pointed out after the page scrolls to it, in milliseconds, as the Mac's. */
    private static readonly highlightHold = 1500;

    /** How the row's fill comes in and goes, as the Mac's feedback and dismissal transitions. */
    private static readonly appearing = motion.feedbackPresentation;
    private static readonly fading = motion.dismissal;

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly page: SettingsPageModel;
    private readonly menus: CoreMenuPresenter;
    private readonly navigation: SettingsPageNavigator;

    /** The page a row's link names, or null on a tab of a Space's page, whose rows have no link. */
    private readonly destination: SettingsDestination | null;

    // #endregion

    // #region Constructors

    /** The links of `page`, which `question` asked for, whose menus open on `menus` and whose target `navigation` holds. */
    public constructor(
        session: Session,
        page: SettingsPageModel,
        menus: CoreMenuPresenter,
        navigation: SettingsPageNavigator,
        question: SettingsPageQuestion,
    ) {
        this.session = session;
        this.page = page;
        this.menus = menus;
        this.navigation = navigation;
        this.destination = "destination" in question ? question.destination : null;
    }

    // #endregion

    // #region Actions - Target

    /**
     * Scrolls `section`'s place to the top when the target names it and no
     * row; or, as the page's first section, the page to its top where the
     * target names no section, a section the page doesn't draw, or a row its
     * section doesn't hold, rather than leaving the page where it was.
     */
    public section(section: SettingsPageSection): Attachment<HTMLElement> {
        return (element) => {
            const target = this.navigation.target;
            if (!target) return;
            const sections = this.page.content?.sections ?? [];
            const named = sections.find((candidate) => candidate.section === target.section);
            const holdsRow = !target.item || (named?.rows.some((row) => row.item === target.item) ?? false);
            const reachesSection = named === section && holdsRow;
            const reachesTop = (!named || !holdsRow) && section === sections[0];
            if (named === section && target.item && holdsRow) return;
            if (!reachesSection && !reachesTop) return;
            requestAnimationFrame(() => {
                if (this.navigation.target !== target) return;
                if (reachesSection) element.firstElementChild?.scrollIntoView({ block: "start" });
                else element.closest(".settings-scroll")?.scrollTo({ top: 0 });
                this.navigation.reachedTarget();
            });
        };
    }

    /** Scrolls the row `item` of `section` to the centre and points it out when the target names it. */
    public row(section: SettingsSection, item: SettingsItem): Attachment<HTMLElement> {
        return (element) => {
            const target = this.navigation.target;
            if (!target || target.section !== section || target.item !== item) return;
            requestAnimationFrame(() => {
                if (this.navigation.target !== target) return;
                const row = element.firstElementChild;
                row?.scrollIntoView({ block: "center" });
                if (row) this.pointOut(row);
                this.navigation.reachedTarget();
            });
        };
    }

    /** Fills `row` with the target fill, holds it, then lets it fade, leaving the row as it was. */
    private pointOut(row: Element): void {
        const fill = { backgroundColor: "var(--settings-target-fill)" };
        const clear = { backgroundColor: "transparent" };
        const appearing = SettingsPageLinks.play(row, clear, fill, Timed.of(SettingsPageLinks.appearing));
        setTimeout(() => {
            const fading = SettingsPageLinks.play(row, fill, clear, Timed.of(SettingsPageLinks.fading));
            void fading.finished.then(
                () => {
                    appearing.cancel();
                    fading.cancel();
                },
                () => undefined,
            );
        }, SettingsPageLinks.highlightHold);
    }

    /** Moves `row` from `from` to `to` on `timing`, holding where it ends, at once when the person asked for less motion. */
    private static play(row: Element, from: Keyframe, to: Keyframe, timing: Timed): Animation {
        return row.animate([from, to], {
            duration: Timed.reducesMotion() ? 0 : timing.duration,
            easing: timing.css,
            fill: "forwards",
        });
    }

    // #endregion

    // #region Actions - Menu

    /**
     * Opens `row`'s menu where the person asked for it: the core's Copy Link
     * where the row has a link, and its reset while it has one, as the Mac's
     * `CrestSettingRow` offers it.
     */
    public openMenu(event: MouseEvent, section: SettingsSection, row: SettingsRow): void {
        // A field in the row keeps its own Cut, Copy and Paste.
        if (SettingsPageLinks.isEditable(event.target)) return;
        const question = this.destination
            ? SettingsRowMenu({ destination: this.destination, section, item: row.item })
            : null;
        const reset = row.isEnabled ? row.reset : null;
        if (!question && !reset) return;
        event.preventDefault();
        event.stopPropagation();
        void this.present({ clientX: event.clientX, clientY: event.clientY, label: row.title }, question, reset);
    }

    /** Shows the core's rows for `question`, then the reset, at `point`. A question the core refuses adds no rows. */
    private async present(
        point: MenuPoint,
        question: SettingsRowMenu | null,
        reset: SettingsCommit | null,
    ): Promise<void> {
        const answer = question ? await this.session.core.query(question).catch(SettingsPageLinks.refusedAsNone) : null;
        const lines = this.menus.linesOf(answer?.rows ?? []);
        if (reset) lines.push(new SettingsResetLine(this.page, reset));
        await this.menus.layer.present(point, lines);
    }

    /** Whether `target` is, or sits in, a field the person types in. */
    private static isEditable(target: EventTarget | null): boolean {
        if (!(target instanceof Element)) return false;
        return target.closest("input, textarea, select, [contenteditable]:not([contenteditable='false'])") !== null;
    }

    /** No answer for a question the core refused; any other failure goes on. */
    private static refusedAsNone(error: unknown): null {
        if (error instanceof CoreRejection) return null;
        throw error;
    }

    // #endregion
}
