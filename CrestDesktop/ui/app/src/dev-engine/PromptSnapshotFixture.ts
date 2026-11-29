import {
    AuthenticationChallenged,
    AuthenticationScheme,
    type EngineCommand,
    JavaScriptDialogKind,
    PermissionRequested,
    PromptWithdrawn,
    ScriptDialogOpened,
    type SettleAuthentication,
    type SettleScriptDialog,
    SitePermission,
} from "@crest/contracts";
import type { EngineBindingHandler, RegisteredEngine } from "@crest/core-client";

import type { DevEngine } from "./DevEngine";

// #region Types

interface PromptSnapshotFixtureHost {
    crestPromptSnapshotFixture?: PromptSnapshotFixture;
}

interface AuthenticationSettlement {
    count: number;
    submitted: boolean;
}

interface ScriptSettlement {
    count: number;
    accepted: boolean;
}

// #endregion

/** Emits offline engine events and observes settlements for the desktop snapshot harness. */
export class PromptSnapshotFixture implements EngineBindingHandler {
    // #region Variables

    private readonly development: DevEngine;
    private engine: RegisteredEngine | undefined;
    private readonly authentication: Map<string, AuthenticationSettlement>;
    private readonly scripts: Map<string, ScriptSettlement>;

    private get registered(): RegisteredEngine {
        if (!this.engine) throw new Error("The development engine has received no commands.");
        return this.engine;
    }

    // #endregion

    // #region Constructors

    private constructor(development: DevEngine) {
        this.development = development;
        this.engine = undefined;
        this.authentication = new Map();
        this.scripts = new Map();
    }

    // #endregion

    // #region Actions - Binding

    /** Exposes the fixture in the harness session that requested it. */
    public static install(development: DevEngine): PromptSnapshotFixture {
        const host = globalThis as PromptSnapshotFixtureHost;
        return (host.crestPromptSnapshotFixture = new PromptSnapshotFixture(development));
    }

    /** Runs the usual development command and observes the prompt settlements. */
    public run(command: EngineCommand, engine: RegisteredEngine): void {
        this.engine = engine;
        const observer = this[command.$kind as keyof Pick<this, "SettleAuthentication" | "SettleScriptDialog">] as
            ((answer: EngineCommand) => void) | undefined;
        observer?.call(this, command);
        this.development.run(command, engine);
    }

    /** Counts the engine's sign-in replies without retaining either credential field. */
    public SettleAuthentication(command: SettleAuthentication): void {
        const count = (this.authentication.get(command.promptId)?.count ?? 0) + 1;
        this.authentication.set(command.promptId, { count, submitted: command.credential !== null });
    }

    /** Counts the engine's script replies and records whether the dialog was accepted. */
    public SettleScriptDialog(command: SettleScriptDialog): void {
        const count = (this.scripts.get(command.promptId)?.count ?? 0) + 1;
        this.scripts.set(command.promptId, { count, accepted: command.accepted });
    }

    /** Reports whether the core settled a sign-in exactly once with a credential. */
    public signedIn(promptId: string): boolean {
        const answer = this.authentication.get(promptId);
        return answer?.count === 1 && answer.submitted;
    }

    /** Reports whether the core settled a script dialog exactly once with the expected answer. */
    public answered(promptId: string, accepted: boolean): boolean {
        const answer = this.scripts.get(promptId);
        return answer?.count === 1 && answer.accepted === accepted;
    }

    // #endregion

    // #region Actions - Prompts

    /** Opens a script alert for a live page. */
    public alert(pageId: string, sourceUrl: string): Promise<string> {
        return this.script(pageId, sourceUrl, JavaScriptDialogKind.Alert, "Your draft is ready.");
    }

    /** Opens a script confirmation for a live page. */
    public confirm(pageId: string, sourceUrl: string): Promise<string> {
        return this.script(pageId, sourceUrl, JavaScriptDialogKind.Confirm, "Send this draft?");
    }

    /** Opens a script question with an editable default answer. */
    public text(pageId: string, sourceUrl: string): Promise<string> {
        return this.script(pageId, sourceUrl, JavaScriptDialogKind.Prompt, "Name this draft.", "Meeting notes");
    }

    /** Opens the script question that asks whether to leave a page. */
    public beforeUnload(pageId: string, sourceUrl: string): Promise<string> {
        return this.script(pageId, sourceUrl, JavaScriptDialogKind.BeforeUnload, "");
    }

    /** Reports a Basic HTTP authentication challenge from the page's origin. */
    public async signIn(pageId: string, sourceUrl: string): Promise<string> {
        const promptId = crypto.randomUUID();
        const source = new URL(sourceUrl);
        await this.registered.report(
            AuthenticationChallenged({
                promptId,
                pageId,
                question: {
                    url: sourceUrl,
                    host: source.hostname,
                    port: source.port ? Number(source.port) : 443,
                    realm: "Draft Library",
                    scheme: AuthenticationScheme.Basic,
                    isProxy: false,
                    previousFailures: 0,
                },
            }),
        );
        return promptId;
    }

    /** Reports a camera request from the top frame or a different origin inside it. */
    public async camera(pageId: string, topHost: string, requestHost: string): Promise<string> {
        const promptId = crypto.randomUUID();
        await this.registered.report(
            PermissionRequested({
                promptId,
                pageId,
                question: {
                    permission: SitePermission.camera,
                    origin: { scheme: "https", host: requestHost, port: 443 },
                    topLevelOrigin: { scheme: "https", host: topHost, port: 443 },
                },
            }),
        );
        return promptId;
    }

    /** Withdraws a permission request the fixture no longer needs. */
    public withdrawPermission(promptId: string): Promise<void> {
        return this.registered.report(PromptWithdrawn({ promptId }));
    }

    private async script(
        pageId: string,
        sourceUrl: string,
        kind: JavaScriptDialogKind,
        message: string,
        defaultText = "",
    ): Promise<string> {
        const promptId = crypto.randomUUID();
        await this.registered.report(
            ScriptDialogOpened({ promptId, pageId, question: { kind, message, defaultText, sourceUrl } }),
        );
        return promptId;
    }

    // #endregion
}
