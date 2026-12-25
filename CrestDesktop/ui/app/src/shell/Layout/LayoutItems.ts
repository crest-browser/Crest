import {
    type BrowserCommand,
    type LayoutItem,
    type LayoutPiece,
    type LayoutPieceRole,
    type LayoutRow,
    visitLayoutItem,
} from "@crest/contracts";

import { LayoutPiecesReader } from "./LayoutPiecesReader";
import { LayoutRowReader } from "./LayoutRowReader";

/** Reads what an edge of a layout holds: the pieces in it, and the rows its items make. */
export class LayoutItems {
    // #region Static Variables

    private static readonly piecesOf = new LayoutPiecesReader();

    private static readonly rowOf = new LayoutRowReader();

    // #endregion

    // #region Actions - Reading

    /** Every piece in `items`, in reading order. */
    public static pieces(items: readonly LayoutItem[]): readonly LayoutPiece[] {
        return items.flatMap((item) => visitLayoutItem(item, LayoutItems.piecesOf));
    }

    /** The row `item` is, or null for a piece that stands alone. */
    public static row(item: LayoutItem): LayoutRow | null {
        return visitLayoutItem(item, LayoutItems.rowOf);
    }

    /** Whether a piece in `items` fills `role`. */
    public static fill(items: readonly LayoutItem[], role: LayoutPieceRole): boolean {
        return LayoutItems.pieces(items).some((piece) => piece.kind.role === role);
    }

    /** Whether a button in `items` runs `command`. */
    public static run(items: readonly LayoutItem[], command: BrowserCommand): boolean {
        return LayoutItems.pieces(items).some((piece) => piece.actions?.cells.some((cell) => cell.command === command));
    }

    // #endregion
}
