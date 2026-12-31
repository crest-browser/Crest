import {
    type AnswerOfQuery,
    ChangeResponder,
    ChooseMenuEntry,
    type CommandContext,
    type InterfaceLayoutDirection,
    type MenuAnswer,
    type MenuChoice,
    type MenuReplied,
    type MenuReply,
    type MenuReplyPerformer,
    type MenuRow,
    performMenuReply,
    type Query,
    type Rejection,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../../Session";
import { CoreMenuLines } from "./CoreMenuLines";
import type { MenuLayer, MenuPoint } from "./MenuLayer.svelte";
import type { MenuLine } from "./MenuLine";

// #region Types

/** One of the core's questions whose answer is a menu, such as `TabContextMenu`. */
export type MenuQuestion = {
    [Kind in Query["$kind"]]: AnswerOfQuery<Extract<Query, { readonly $kind: Kind }>> extends MenuAnswer
        ? Extract<Query, { readonly $kind: Kind }>
        : never;
}[Query["$kind"]];

/** A question ready to ask, or one that waits for what it asks about, null when it no longer applies. */
export type PendingMenuQuestion = MenuQuestion | Promise<MenuQuestion | null>;

/** Whether a captured context may still send a choice. */
export interface MenuChoiceScope {
    readonly isCurrent: boolean;
    /** The row's choice was sent, and `refusal` answers why the core turned it down, or null once it took it. */
    didChoose?(choice: MenuChoice, refusal: Promise<Rejection | null>): void;
    /** A menu with its own editor receives its replies in the scope that opened it. */
    didReply?(reply: MenuReply): void;
}

/** What a choice is sent with: the window's context as the command runs (`WindowCommandContext`). */
export interface MenuCommandContext {
    current(): CommandContext;
}

interface MenuDelivery {
    readonly context: CommandContext;
    readonly scope?: MenuChoiceScope;
}

// #endregion

/**
 * Presents a menu the core answers, as the Mac's menus present the core's
 * rows: it asks the core the question, shows the rows on the window's menu
 * layer, and when the person chooses a row, sends the core that row's choice
 * in one `ChooseMenuEntry`, with the window's context. What a choice does,
 * whether a refusal is announced and what the sidebar selects afterwards
 * are the core's; work only the window can do comes back to the window's
 * performer by itself.
 */
export class CoreMenuPresenter extends ChangeResponder<MenuDelivery> {
    // #region Variables

    private readonly session: Session;
    private readonly context: MenuCommandContext;
    private readonly lines: CoreMenuLines;
    private readonly replies: MenuReplyPerformer | undefined;

    /** The window's menu layer, which a menu the window builds from what it holds, such as a Settings row's options, opens on. */
    public readonly layer: MenuLayer;

    /** Whether one of the window's menus shows, which keeps a floating sidebar out and the window's keys away. */
    public get showsMenu(): boolean {
        return this.layer.isOpen;
    }

    /** The window and page a command would act on now, which a menu that lists commands asks with. */
    public get commandContext(): CommandContext {
        return this.context.current();
    }

    /** Which way the window reads, which a menu that steps left and right asks with. */
    public get layoutDirection(): InterfaceLayoutDirection {
        return this.commandContext.layoutDirection;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session, context: MenuCommandContext, layer: MenuLayer, replies?: MenuReplyPerformer) {
        super();
        this.session = session;
        this.context = context;
        this.layer = layer;
        this.lines = new CoreMenuLines(this);
        this.replies = replies;
    }

    // #endregion

    // #region Actions - Presenting

    /**
     * Asks the core `question` and shows its rows at `point`, with the keys
     * starting on row `highlighted`, or on none; answers once the menu has gone.
     */
    public async open(
        point: MenuPoint,
        question: PendingMenuQuestion,
        scope?: MenuChoiceScope,
        highlighted = -1,
    ): Promise<void> {
        if (scope && !scope.isCurrent) return;
        const asked = await question;
        if (!asked) return;
        const menu = await this.session.core.query(asked);
        if (scope && !scope.isCurrent) return;
        const lines = scope ? new CoreMenuLines(this, scope) : this.lines;
        await this.layer.present(point, lines.of(menu.rows), highlighted);
    }

    /**
     * The lines that show `rows`, which the core answered as part of a menu
     * the window puts together with rows of another's, as a page's context
     * menu holds its engine's; choosing one sends its choice as `open`'s do.
     */
    public linesOf(rows: readonly MenuRow[]): MenuLine[] {
        return this.lines.of(rows);
    }

    /** Shows the menu `question` answers where `event`, a right click, happened, in place of the system's. */
    public openAt(event: MouseEvent, question: PendingMenuQuestion, scope?: MenuChoiceScope): void {
        event.preventDefault();
        event.stopPropagation();
        const label = event.currentTarget instanceof Element ? this.anchorLabel(event.currentTarget) : undefined;
        void this.open({ clientX: event.clientX, clientY: event.clientY, label }, question, scope);
    }

    /** Shows the menu `question` answers below `anchor`, a button that opens it, `gap` pixels under its edge. */
    public openBelow(anchor: Element, question: PendingMenuQuestion, gap = 0, scope?: MenuChoiceScope): void {
        const bounds = anchor.getBoundingClientRect();
        void this.open(
            { clientX: bounds.left, clientY: bounds.bottom + gap, label: this.anchorLabel(anchor) },
            question,
            scope,
        );
    }

    /**
     * Shows the menu `question` answers below `anchor`, `gap` pixels under its
     * edge, with the keys starting on its first row when `highlightsFirst`, as
     * a menu opened from the keyboard does; answers once the menu has gone.
     */
    public showBelow(
        anchor: Element,
        question: MenuQuestion,
        gap = 0,
        highlightsFirst = false,
        scope?: MenuChoiceScope,
    ): Promise<void> {
        const bounds = anchor.getBoundingClientRect();
        return this.open(
            { clientX: bounds.left, clientY: bounds.bottom + gap, label: this.anchorLabel(anchor) },
            question,
            scope,
            highlightsFirst ? 0 : -1,
        );
    }

    private anchorLabel(anchor: Element): string | undefined {
        return anchor.getAttribute("aria-label") ?? anchor.textContent?.trim() ?? undefined;
    }

    // #endregion

    // #region Actions - Choosing

    /**
     * Sends the core `choice`, a row's, with the window's context. The core
     * announces a refusal the person should hear about, so a refusal that
     * reaches here means the row had nothing to do.
     */
    public choose(choice: MenuChoice): void {
        void this.send(choice);
    }

    /** Sends `choice` as `choose` does, and answers why the core refused it, or null, for a surface that asks about it. */
    public async send(choice: MenuChoice, scope?: MenuChoiceScope): Promise<Rejection | null> {
        try {
            const context = this.context.current();
            const changes = await this.session.core.send(ChooseMenuEntry({ choice, context, surface: null }));
            if (!scope || scope.isCurrent) for (const change of changes) this.respond(change, { context, scope });
            return null;
        } catch (error) {
            if (!(error instanceof CoreRejection)) throw error;
            return error.rejection;
        }
    }

    /** Only the choosing presenter reads a reply. A window applying the batch never replays it. */
    public override menuReplied(change: MenuReplied, { context, scope }: MenuDelivery): void {
        if (change.windowId !== context.windowId) return;
        if (scope?.didReply) return scope.didReply(change.reply);
        if (!this.replies) throw new Error("This menu has no recipient for its reply.");
        performMenuReply(change.reply, this.replies);
    }

    // #endregion
}
