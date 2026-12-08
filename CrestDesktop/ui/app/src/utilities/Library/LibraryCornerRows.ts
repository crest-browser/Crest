import {
    type DownloadUtilityRow,
    type UtilityListAnswer,
    type UtilityListAnswerVisitor,
    type UtilityListRowVisitor,
    type UtilityListSections,
    visitUtilityListAnswer,
    visitUtilityListRow,
} from "@crest/contracts";

/**
 * The download rows of a Space's Downloads list, of every section, by id,
 * which the Library button's corner draws its files and its list's rows
 * from, in the core's words.
 */
export class LibraryCornerRows
    implements UtilityListAnswerVisitor<DownloadUtilityRow[]>, UtilityListRowVisitor<DownloadUtilityRow[]>
{
    // #region Static Variables

    private static readonly shared = new LibraryCornerRows();

    // #endregion

    // #region Constructors

    private constructor() {}

    // #endregion

    // #region Actions - Reading

    /** The download rows `answer` lists, by id; none where it lists nothing. */
    public static of(answer: UtilityListAnswer | null): ReadonlyMap<string, DownloadUtilityRow> {
        const rows = answer ? visitUtilityListAnswer(answer, LibraryCornerRows.shared) : [];
        return new Map(rows.map((row) => [row.id, row]));
    }

    public utilityListEmpty(): DownloadUtilityRow[] {
        return [];
    }

    public utilityListSections(answer: UtilityListSections): DownloadUtilityRow[] {
        return answer.sections.flatMap((section) => section.rows.flatMap((row) => visitUtilityListRow(row, this)));
    }

    public archiveUtilityRow(): DownloadUtilityRow[] {
        return [];
    }

    public historyUtilityRow(): DownloadUtilityRow[] {
        return [];
    }

    public downloadUtilityRow(row: DownloadUtilityRow): DownloadUtilityRow[] {
        return [row];
    }

    // #endregion
}
