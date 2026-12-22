namespace CrestCore.Contracts;

/// The identities a shown layout hands on to the pieces and rows of a layout
/// that replaces it, as a preset does: each piece takes the identity of the
/// first piece of its kind not yet taken, and each row that of the row its
/// first piece stood in. What only moves stays the same piece, so a window
/// moves it to its new place rather than making it again.
internal sealed class LayoutIdentities {
    #region Variables

    /// The identities of the shown pieces of each kind not yet taken, in order.
    private readonly Dictionary<LayoutPieceKind, Queue<Guid>> pieces = [];

    /// The shown row each item stood in, by the item's identity.
    private readonly Dictionary<Guid, Guid> rows = [];

    /// The shown rows whose identities a row has taken.
    private readonly HashSet<Guid> takenRows = [];

    #endregion

    #region Constructors

    internal LayoutIdentities(DeviceLayout shown) {
        foreach (var piece in shown.Pieces()) {
            if (!pieces.TryGetValue(piece.Kind, out var kept)) pieces[piece.Kind] = kept = new();
            kept.Enqueue(piece.Id);
        }
        foreach (var row in shown.Descendants().OfType<LayoutRow>())
            foreach (var item in row.Items) rows.TryAdd(item.Id, row.Id);
    }

    #endregion

    #region Actions - Identifying

    /// The identity `piece` takes.
    internal Guid Piece(LayoutPiece piece) => pieces.TryGetValue(piece.Kind, out var kept) && kept.TryDequeue(out var id) ? id : piece.Id;

    /// The identity `row` takes, its items already given theirs.
    internal Guid Row(LayoutRow row) =>
        row.Items.Count > 0 && rows.TryGetValue(row.Items[0].Id, out var id) && takenRows.Add(id) ? id : row.Id;

    #endregion
}
