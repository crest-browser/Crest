import type { LayoutForm, LayoutPiece } from "@crest/contracts";

import type { LayoutPieces } from "./LayoutPieces.svelte";

/** What each piece's component is given: the piece, the way it stands, and the window's parts. */
export interface LayoutPieceProps {
    readonly piece: LayoutPiece;
    readonly form: LayoutForm;
    readonly pieces: LayoutPieces;
}
