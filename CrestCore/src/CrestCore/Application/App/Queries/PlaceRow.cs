using CrestCore.Application;

namespace CrestCore.Contracts;

/// Where a row's pieces stand along `Width`, as the platform measures them,
/// `Gap` apart: what gives way where the row runs short, folded into a More
/// menu `MoreWidth` wide where `Folds`, never those in `KeptInView`, as the
/// layout's description names them, and how the rest share the room.
/// Where `KeepsInReach`, as in the layout editor, a row that holds more than
/// fits narrows every piece until it fits. `HiddenButtons` names the action
/// cells the window left out the last time the pointer and keyboard moved away.
public sealed record PlaceRow(LayoutRow Row, double Width, double Gap, bool Folds, double MoreWidth,
    IReadOnlyList<Guid> KeptInView, IReadOnlyList<LayoutMeasure> Measures, bool KeepsInReach,
    IReadOnlyList<Guid>? HiddenButtons = null) : Query<LayoutRowPlacement> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override LayoutRowPlacement Answer(CrestApp app) {
        // The shells normally measure the pieces in order. Build an index
        // only if a piece was omitted or the measurements arrived out of order.
        Dictionary<Guid, LayoutMeasure>? byId = null;
        var entries = new List<LayoutRowFit.Entry>(Measures.Count);
        for (var i = 0; i < Row.Items.Count; i++) {
            if (Row.Items[i] is not LayoutPiece piece) continue;
            LayoutMeasure measure;
            if (byId is null && entries.Count < Measures.Count && Measures[entries.Count].ComponentId == piece.Id) {
                measure = Measures[entries.Count];
            } else {
                if (byId is null) {
                    byId = new(Measures.Count);
                    foreach (var item in Measures) byId.TryAdd(item.ComponentId, item);
                }
                if (!byId.TryGetValue(piece.Id, out var found)) continue;
                measure = found;
            }
            entries.Add(new(piece.Component, measure.Least, measure.Full, measure.Grows, measure.Whole));
        }
        return new LayoutRowFit(entries, Gap, Folds, MoreWidth, piece => KeptInView.Contains(piece.Id), KeepsInReach,
            HiddenButtons).Fit(Width);
    }

    #endregion
}
