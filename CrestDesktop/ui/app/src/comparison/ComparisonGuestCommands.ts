import type { ClosePage, CreatePage, EngineCommand, EraseProfileData, LoadPage } from "@crest/contracts";
import type { RegisteredEngine } from "@crest/core-client";

import type { ComparisonGuests } from "./ComparisonGuests";

// #region Types

type CommandOf<K extends EngineCommand["$kind"]> = Extract<EngineCommand, { $kind: K }>;

/**
 * One method for each command the core issues an engine, named as the
 * command, so a command the core gains does not compile until the
 * comparison host says what it does with it.
 */
type EngineCommandAnswers = {
    readonly [K in EngineCommand["$kind"]]: (command: CommandOf<K>, engine: RegisteredEngine) => void;
};

// #endregion

/**
 * What the isolated Mac comparison host does with each command the core
 * issues its engine: it makes, loads and closes a guest for a page, and
 * erases a profile's data; it carries nothing else, so every other command
 * meets nothing.
 */
export class ComparisonGuestCommands implements EngineCommandAnswers {
    // #region Variables

    private readonly guests: ComparisonGuests;

    // #endregion

    // #region Constructors

    public constructor(guests: ComparisonGuests) {
        this.guests = guests;
    }

    // #endregion

    // #region Actions - Performing

    /** Does what `command` asks, reporting to `engine`. */
    public perform(command: EngineCommand, engine: RegisteredEngine): void {
        const answer = this[command.$kind] as (command: EngineCommand, engine: RegisteredEngine) => void;
        answer.call(this, command, engine);
    }

    // #endregion

    // #region Actions - Pages

    /** A guest for the page, in the page's profile. */
    public CreatePage(command: CreatePage, engine: RegisteredEngine): void {
        this.guests.adopt(command.pageId, engine);
        this.guests.send("create", command.pageId, command.profileId);
    }

    public LoadPage(command: LoadPage, _engine: RegisteredEngine): void {
        this.guests.send("load", command.pageId, command.url);
    }

    /** The host closes the page's guest, and the page is reported closed at once. */
    public ClosePage(command: ClosePage, engine: RegisteredEngine): void {
        this.guests.send("close", command.pageId);
        this.guests.closed(command.pageId, engine);
    }

    /** The host erases the profile's data and says when it has. */
    public EraseProfileData(command: EraseProfileData, engine: RegisteredEngine): void {
        this.guests.awaitErasure(command.erasureId, engine);
        this.guests.send("erase", command.erasureId, command.profileId);
    }

    // #endregion

    // #region Actions - Nothing to do

    // The host carries no other page, download, extension, prompt or site data
    // work, so each of these meets nothing, as the comparison always had it.

    public AdoptOfferedPage(): void {}
    public ApproveEngineDownload(): void {}
    public CancelEngineDownload(): void {}
    public ChangeEngineExtension(): void {}
    public CheckBeforeUnload(): void {}
    public DownloadExtension(): void {}
    public DropStagedLink(): void {}
    public EndExtensionInstall(): void {}
    public EraseBrowsingData(): void {}
    public EraseSiteData(): void {}
    public ExitPictureInPicture(): void {}
    public GoToHistoryEntry(): void {}
    public GroupPages(): void {}
    public InstallExtensionPackage(): void {}
    public ListEngineExtensions(): void {}
    public MoveEngineExtensionPin(): void {}
    public PauseEngineDownload(): void {}
    public ReadSiteData(): void {}
    public RecoverPage(): void {}
    public RejectOfferedPage(): void {}
    public RemoveEngineDownload(): void {}
    public ResumeEngineDownload(): void {}
    public SettleAuthentication(): void {}
    public SettleDownloadDestination(): void {}
    public SettleExtensionInstall(): void {}
    public SettlePermission(): void {}
    public SettleScriptDialog(): void {}
    public StageNavigation(): void {}

    // #endregion
}
