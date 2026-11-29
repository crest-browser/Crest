import { untrack } from "svelte";
import { Tween } from "svelte/motion";

import { type DownloadBadgeState, DownloadBadgeStateTexts, UtilitySurface } from "@crest/contracts";
import { motion as tokens } from "@crest/design";

import { KeyboardKey } from "../../core/KeyboardKey";
import { showContextMenu } from "../../menus";
import { animatePose, timed } from "../../motion";

/**
 * Controls the sidebar's Common Lists button, matching the Mac's
 * `BrowserSpaceSwitcherCommonListsButton`: press spring feedback, download
 * arrival bounce, accessible labels from `DownloadBadgeState`, and surface
 * chooser context menu.
 */
export class CommonListsButtonController {
    // #region Static Variables

    private static readonly mousePointerType = "mouse";
    private static readonly pressedScale = 0.9;
    private static readonly restingScale = 1;

    // #endregion

    // #region Variables

    private readonly isExpanded: () => boolean;
    private readonly readChosen: () => UtilitySurface;
    private readonly readBadge: () => DownloadBadgeState | null;
    private readonly onChoose: (surface: UtilitySurface) => void;
    private readonly pressed: Tween<number>;

    public get openedSurface(): UtilitySurface {
        return (this.readBadge()?.newCount ?? 0) > 0 ? UtilitySurface.downloads : this.readChosen();
    }

    public get tooltip(): string {
        return DownloadBadgeStateTexts.commonListsTooltip.text;
    }

    public get ariaDescription(): string {
        const state = this.isExpanded()
            ? DownloadBadgeStateTexts.expandedLabel.text
            : DownloadBadgeStateTexts.collapsedLabel.text;
        const label = this.readBadge()?.newDownloadsLabel;
        return label ? `${state}, ${label}` : state;
    }

    public get symbolKey(): string {
        return `${this.openedSurface.name}-${this.readBadge()?.newestUnacknowledgedId ?? ""}`;
    }

    public get symbolStrokeWidth(): number {
        return this.isExpanded() ? 2.25 : 1.75;
    }

    public get transformStyle(): string | undefined {
        return this.pressed.current === CommonListsButtonController.restingScale
            ? undefined
            : `scale(${this.pressed.current})`;
    }

    public get showsBadge(): boolean {
        return (this.readBadge()?.newCount ?? 0) > 0;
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
        readChosen: () => UtilitySurface,
        readBadge: () => DownloadBadgeState | null,
        onChoose: (surface: UtilitySurface) => void,
    ) {
        this.isExpanded = isExpanded;
        this.readChosen = readChosen;
        this.readBadge = readBadge;
        this.onChoose = onChoose;
        const press = timed(tokens.press);
        this.pressed = new Tween(CommonListsButtonController.restingScale, {
            duration: press.duration,
            easing: press.easing,
        });
    }

    // #endregion

    // #region Actions - Input

    public handlePointerDown(event: PointerEvent): void {
        const primary =
            event.pointerType === CommonListsButtonController.mousePointerType
                ? event.button <= 0
                : event.isPrimary !== false;
        if (!primary) return;
        this.pressed.target = CommonListsButtonController.pressedScale;
        const release = (): void => {
            this.pressed.target = CommonListsButtonController.restingScale;
            removeEventListener("pointerup", release);
            removeEventListener("pointercancel", release);
        };
        addEventListener("pointerup", release);
        addEventListener("pointercancel", release);
    }

    public handleKeyDown(event: KeyboardEvent): void {
        if (KeyboardKey.enter.matches(event) && !event.repeat) {
            this.pressed.target = CommonListsButtonController.pressedScale;
        }
    }

    public handleKeyUp(event: KeyboardEvent): void {
        if (KeyboardKey.enter.matches(event)) {
            this.pressed.target = CommonListsButtonController.restingScale;
        }
    }

    public handleBlur(): void {
        this.pressed.target = CommonListsButtonController.restingScale;
    }

    public handleContextMenu(event: MouseEvent): void {
        event.preventDefault();
        const chosen = this.readChosen();
        void showContextMenu(
            { clientX: event.clientX, clientY: event.clientY },
            UtilitySurface.all.map((surface) => ({
                title: surface.title,
                icon: surface.symbol,
                checked: surface === chosen,
                run: () => this.onChoose(surface),
            })),
        );
    }

    /** Bounces the symbol when an unseen download arrives, as the Mac's symbol effect does. */
    public attachBounce(node: HTMLElement): void {
        if (untrack(() => this.readBadge()?.newCount ?? 0) === 0) return;
        animatePose(node, { scale: 0.7 }, { scale: 1 }, { type: "spring", visualDuration: 0.35, bounce: 0.5 });
    }

    // #endregion
}
