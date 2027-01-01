import { type DownloadFolder, SetSpaceDownloadFolder, SettingsLabel } from "@crest/contracts";

import { DownloadFolderPath } from "../DownloadFolderPath";
import type { SettingsCommits } from "./SettingsCommits";
import type { SpaceSettingsCommits } from "./SpaceSettingsCommits.svelte";

/** A folder's display name and the system picker that can change it. The Mac keeps its bookmark out of the page. */
export class SpaceDownloadFolder {
    // #region Variables

    private readonly commits: SettingsCommits;
    private readonly spaceId: () => string;
    private readonly name: () => string | null;

    public readonly choose: (() => void) | null;
    public readonly chooseTitle = SettingsLabel.chooseFolder.text;
    public readonly resetTitle = SettingsLabel.useDownloads.text;

    public get folderName(): string {
        return this.name() ?? SettingsLabel.downloadsFolder.text;
    }

    public get usesOwnFolder(): boolean {
        return this.name() !== null;
    }

    // #endregion

    // #region Constructors

    public constructor(
        commits: SettingsCommits,
        spaceId: () => string,
        name: () => string | null,
        choose: (() => void) | null,
    ) {
        this.commits = commits;
        this.spaceId = spaceId;
        this.name = name;
        this.choose = choose;
    }

    // #endregion

    // #region Actions - Presentation

    /** The desktop shell opens its dialog in the folder the Space uses now. */
    public static inWindow(owner: SpaceSettingsCommits): SpaceDownloadFolder {
        const { session, spaceId } = owner;
        const { shell } = session;
        const folder = (): DownloadFolder | null =>
            session.downloadPreferences().find((choice) => choice.spaceId === spaceId)?.folder ?? null;
        const choose = async (): Promise<void> => {
            const space = owner.current;
            if (!shell || !space) return;
            const title = SettingsLabel.chooseDownloadFolderFor.text.replace("%@", () => space.settings.name);
            const path = await shell.chooseFolder(title, DownloadFolderPath.of(folder())?.path ?? null);
            if (path && owner.isCurrent)
                owner.send(SetSpaceDownloadFolder({ spaceId, folder: new DownloadFolderPath(path).folder }));
        };
        return new SpaceDownloadFolder(
            owner,
            () => spaceId,
            () => folder()?.name ?? null,
            shell ? () => void choose() : null,
        );
    }

    // #endregion

    // #region Actions - Choosing

    /** Sends the Space's downloads back to the Downloads folder. */
    public useDownloads(): void {
        this.commits.send(SetSpaceDownloadFolder({ spaceId: this.spaceId(), folder: null }));
    }

    // #endregion
}
