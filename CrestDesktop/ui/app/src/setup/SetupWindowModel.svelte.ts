import { untrack } from "svelte";
import type { TransitionConfig } from "svelte/transition";

import {
    type Intent,
    performSetupMove,
    type SetupEntry,
    type SetupFinishMove,
    type SetupFlowState,
    type SetupGoMove,
    SetupLabel,
    type SetupLeaveMove,
    type SetupMovePerformer,
    type SetupOfferedButton,
    SetupSpacePlace,
    type SetupWalkChip,
    ShowSetupPlace,
    StartSetup,
} from "@crest/contracts";
import { motion as tokens } from "@crest/design";

import type { Timing } from "../animation/MotionTypes";
import { PoseAnimation } from "../animation/PoseAnimation";
import { Timed } from "../animation/Timed";
import { KeyboardKey } from "../core/KeyboardKey";
import type { Session } from "../Session";
import { SetupHandOver } from "./SetupHandOver";
import type { SetupLauncher } from "./SetupLauncher.svelte";
import { SetupRefusal } from "./SetupRefusal";

/** Setup's published walk and moves, as the Mac's BrowserSetupStepsPanel and BrowserOnboardingFlow take them. */
export class SetupWindowModel implements SetupMovePerformer {
    // #region Static Variables

    /** BrowserSetupWindowMetrics' inset around the preview. */
    public static readonly previewInset = 44;
    private static readonly sideBySideWidth = 1120;
    private static readonly still = { duration: 0 };

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly launcher: SetupLauncher;
    private readonly handOver: SetupHandOver;
    private lastEditedSpaceId = $state<string | null>(null);
    private starting = $state(true);
    private moving = false;
    private takingOver = $state(false);

    /** The root that takes the keyboard and fades into the browser window. */
    public root = $state<HTMLDivElement>();

    /** A refused move's explanation, in the core's words when it has them. */
    public error = $state<string | null>(null);

    /** Whether Setup is finishing, including while its window hands over. */
    public finishing = $state(false);

    /** The size of the room Setup draws over. */
    public size = $state.raw({ width: innerWidth, height: innerHeight });

    /** Whether the room can only fit the steps. */
    public readonly narrow = $derived(this.size.width < SetupWindowModel.sideBySideWidth);

    /** The width of the sheet once the steps share the room with the preview. */
    public readonly stepsWidth = $derived(
        this.narrow ? this.size.width : Math.min(440, Math.max(380, this.size.width / 3)),
    );

    /** The sheet's motion, as the Mac's BrowserSetupWindowContent moves it. */
    public readonly sheetMotion = $derived(Timed.reducesMotion() ? SetupWindowModel.still : tokens.onboardingSheet);

    /** The page's motion each time the walk moves. */
    public readonly stepMotion = $derived(Timed.reducesMotion() ? SetupWindowModel.still : tokens.onboardingStep);

    /** The motion from Setup's paper room to the browser window. */
    public readonly handOverMotion = $derived(
        Timed.reducesMotion() ? SetupWindowModel.still : tokens.onboardingHandOver,
    );

    /** The flow this presentation opened, once its StartSetup answer has arrived. */
    public readonly flow = $derived.by((): SetupFlowState | null => {
        this.session.coreVersion;
        return this.starting ? null : this.session.core.state.setupFlow;
    });

    private readonly draft = $derived.by(() => (this.session.coreVersion, this.session.core.state.setupDraft));

    /** The first draft Space, ready beneath the welcome. */
    public readonly firstSpaceId = $derived(this.draft?.spaces[0]?.spaceId ?? null);

    /** The Space being edited, or the last edited Space kept in view on steps that edit none. */
    public readonly shownSpaceId = $derived(
        this.flow?.walk.editedSpaceId ?? this.lastEditedSpaceId ?? this.firstSpaceId,
    );

    /** The look of the preview's Space, which colors the paper room. */
    public readonly shownLook = $derived(
        this.draft?.spaces.find((space) => space.spaceId === this.shownSpaceId)?.customization.branding ?? null,
    );

    /** Whether the preview and sheet are moving into the browser window. */
    public get isTakingOver(): boolean {
        return this.takingOver;
    }

    // #endregion

    // #region Constructors

    /** Opens Setup for this window and gives it the keyboard while it is showing. */
    public constructor(session: Session, entry: SetupEntry, launcher: SetupLauncher) {
        this.session = session;
        this.launcher = launcher;
        this.handOver = new SetupHandOver(session, launcher);
        const held = launcher.shown?.held;
        void this.send(StartSetup({ workspaceId: session.workspaceId, entry })).then(
            (started) => (this.starting = !started),
        );

        $effect(() => {
            const before = document.title;
            document.title = SetupLabel.windowTitle.text;
            const resize = (): void => {
                this.size = { width: innerWidth, height: innerHeight };
            };
            const keyDown = (event: KeyboardEvent): void => this.keyDown(event);
            addEventListener("resize", resize);
            addEventListener("keydown", keyDown);
            return () => {
                document.title = before;
                removeEventListener("resize", resize);
                removeEventListener("keydown", keyDown);
            };
        });
        $effect(() => {
            if (!held) this.root?.focus();
        });
        $effect.pre(() => {
            const edited = this.flow?.walk.editedSpaceId;
            if (edited) this.lastEditedSpaceId = edited;
        });
        $effect(() => {
            if (!this.takingOver || !this.root) return;
            const root = this.root;
            untrack(() => {
                void PoseAnimation.play(root, { opacity: 1 }, { opacity: 0 }, this.handOverMotion).finished.then(
                    () => this.launcher.close(),
                    () => undefined,
                );
            });
        });
    }

    // #endregion

    // #region Actions - Walking

    /** Presses an offered button when it can be taken. */
    public press(button: SetupOfferedButton): void {
        if (!this.moving && !this.finishing && button.isEnabled) performSetupMove(button.move, this);
    }

    /** Opens the place the core's chip names. */
    public openStep(chip: SetupWalkChip): void {
        if (!this.moving && !this.finishing) void this.send(chip.open);
    }

    /** Opens a draft Space's page. */
    public openSpace(spaceId: string): void {
        if (!this.moving && !this.finishing) void this.send(ShowSetupPlace({ place: SetupSpacePlace({ spaceId }) }));
    }

    /** Presses the core's way on, including when Return acts as the default button. */
    public pressForward(): void {
        const forward = this.flow?.walk.forward;
        if (forward) this.press(forward);
    }

    /** Sends the place change the core offered. */
    public setupGoMove(move: SetupGoMove): void {
        void this.send(move.show);
    }

    /** Finishes Setup and fades its paper room after the browser window draws underneath. */
    public setupFinishMove(move: SetupFinishMove): void {
        const opening = this.handOver.finish(move);
        this.finishing = true;
        this.error = null;
        void this.takeOver(opening);
    }

    /** Closes Setup when the walk offers to leave. */
    public setupLeaveMove(_move: SetupLeaveMove): void {
        this.launcher.close();
    }

    private async takeOver(opening: Promise<void>): Promise<void> {
        try {
            await opening;
            requestAnimationFrame(() =>
                requestAnimationFrame(() => {
                    this.takingOver = true;
                }),
            );
        } catch (failure) {
            this.error = SetupRefusal.of(failure).message;
            this.finishing = false;
        }
    }

    private async send(intent: Intent): Promise<boolean> {
        this.moving = true;
        try {
            await this.session.core.send(intent);
            this.error = null;
            return true;
        } catch (failure) {
            this.error = SetupRefusal.of(failure).message;
            return false;
        } finally {
            this.moving = false;
        }
    }

    private keyDown(event: KeyboardEvent): void {
        if (!KeyboardKey.enter.matches(event) || event.defaultPrevented || event.isComposing) return;
        const target = event.target instanceof Element ? event.target : null;
        if (target?.closest("button, select, textarea, [role=dialog], [contenteditable]")) return;
        event.preventDefault();
        this.pressForward();
    }

    // #endregion

    // #region Actions - Motion

    /** The translated pose for the preview of Crest beside the steps. */
    public preview(landing: boolean): { x: number; y: number; opacity: number } {
        const inset = SetupWindowModel.previewInset;
        if (this.takingOver) return { x: -(this.stepsWidth + inset), y: -inset, opacity: 1 };
        if (landing) return { x: this.size.width - this.stepsWidth, y: 0, opacity: 0 };
        return { x: 0, y: 0, opacity: 1 };
    }

    /** The CSS transitions that move each property toward its target. */
    public static transitions(properties: readonly string[], timing: Timing): string {
        return properties.map((property) => Timed.transitionStyle(property, timing)).join(", ");
    }

    /** Keeps a control in place while the surrounding sheet fades out. */
    public static keepOnSheet(_node: Element, timing: Timing): TransitionConfig {
        const { duration, delay } = Timed.of(timing);
        return { duration, delay };
    }

    /** Slides a page from or to its offset, in percent of its width. */
    public static slide(_node: Element, { offset, timing }: { offset: number; timing: Timing }): TransitionConfig {
        const { duration, delay, easing } = Timed.of(timing);
        return { duration, delay, easing, css: (_t, u) => `transform: translateX(${offset * u}%)` };
    }

    // #endregion
}
