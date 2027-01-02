import {
    type ArchiveUtilityRow,
    type DownloadUtilityRow,
    type HistoryUtilityRow,
    type SpaceState,
    type UtilityListRow,
    type UtilityListRowVisitor,
    visitUtilityListRow,
} from "@crest/contracts";

import type { Downloads } from "../Downloads.svelte";
import type { Session } from "../Session";
import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import { DownloadRowMenus } from "../shell/DownloadsPanel/DownloadRowMenus";
import DownloadListRow from "./DownloadListRow.svelte";
import DownloadTile from "./Library/DownloadTile.svelte";
import LibraryPage from "./Library/LibraryPage.svelte";
import type { UtilityListModel } from "./UtilityListModel.svelte";
import { UtilityView } from "./UtilityView";

/** The same Library actions drive the list and the grid. */
export class UtilityRowView implements UtilityListRowVisitor<UtilityView> {
    // #region Variables

    private readonly list: UtilityListModel;
    private readonly session: Session;
    private readonly space: SpaceState;
    private readonly downloads: Downloads | null;
    private readonly menus: CoreMenuPresenter;
    private readonly tile: boolean;

    // #endregion

    // #region Constructors

    public constructor(
        list: UtilityListModel,
        session: Session,
        space: SpaceState,
        downloads: Downloads | null,
        menus: CoreMenuPresenter,
        tile = false,
    ) {
        this.list = list;
        this.session = session;
        this.space = space;
        this.downloads = downloads;
        this.menus = menus;
        this.tile = tile;
    }

    // #endregion

    // #region Actions - Rows

    /** The component that draws `row`, with its props. */
    public of(row: UtilityListRow): UtilityView {
        return visitUtilityListRow(row, this);
    }

    public archiveUtilityRow(row: ArchiveUtilityRow): UtilityView {
        return this.page(row);
    }

    public historyUtilityRow(row: HistoryUtilityRow): UtilityView {
        return this.page(row);
    }

    private page(row: ArchiveUtilityRow | HistoryUtilityRow): UtilityView {
        return UtilityView.of(LibraryPage, { row, list: this.list, session: this.session, tile: this.tile });
    }

    public downloadUtilityRow(row: DownloadUtilityRow): UtilityView {
        return UtilityView.of(this.tile ? DownloadTile : DownloadListRow, {
            row,
            session: this.session,
            downloads: this.downloads,
            menus: new DownloadRowMenus(this.session, this.space, this.menus, this.list),
        });
    }

    // #endregion
}
