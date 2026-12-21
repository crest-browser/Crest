using CrestCore.Application;

namespace CrestCore.Contracts;

/// Where a row's pieces stand along `Width`, as the platform measures them,
/// `Gap` apart: what gives way where the row runs short, folded into a More
/// menu `MoreWidth` wide where `Folds`, and how the rest share the room.
public sealed record PlaceRow(LayoutRow Row, double Width, double Gap, bool Folds, double MoreWidth,
    IReadOnlyList<LayoutMeasure> Measures) : Query<LayoutRowPlacement> {
    #region Actions - Answering

    internal override LayoutRowPlacement Answer(CrestApp app) {
        var measured = Measures.ToDictionary(measure => measure.ComponentId);
        var entries = Row.Items.OfType<LayoutPiece>()
            .Where(piece => measured.ContainsKey(piece.Id))
            .Select(piece => new LayoutRowFit.Entry(LayoutComponent.Of(piece), measured[piece.Id].Least, measured[piece.Id].Full,
                measured[piece.Id].Grows))
            .ToList();
        var layout = app.Device.Layout;
        return new LayoutRowFit(entries, Gap, Folds, MoreWidth, layout.KeepsInView).Fit(Width);
    }

    #endregion
}
