using CrestCore.Contracts;

namespace CrestCore.Application;

internal sealed partial class WindowLayoutPass {
    #region Actions - Sizing

    /// How each component of `edges` and of the corners' own rows sizes
    /// where it stands, and each button the address fields among them hold,
    /// the Site Controls `route` asks from included. The pinned tabs are left
    /// out: how far they reach is each Space's own.
    private IReadOnlyList<LayoutComponentSizing> Sizings(
        IReadOnlyList<LayoutEdgePlacement> edges, IReadOnlyList<LayoutCornerPlacement> corners, LayoutPiece? route) {
        List<LayoutComponentSizing> sizings = [];
        void Stand(IEnumerable<LayoutPiece> pieces, LayoutForm form, LayoutGridFacts grid, bool spansRows = false) {
            var where = new LayoutSizingFacts(form, IsHeld: false, grid, spansRows, InEditor: false, PinReach: null, facts.Drawing);
            foreach (var piece in pieces) {
                if (!piece.Kind.Role.StandsAsPins) sizings.Add(new(piece.Id, piece.Component.Sizing(where)));
                if (form.IsRail) continue;
                var asking = piece.Id == route?.Id ? piece.Component.AskingSiteControls : null;
                foreach (var held in (piece.Holds ?? []).Concat(asking is null ? [] : [asking]))
                    sizings.Add(new(held.Id, new LayoutPiece(held.Id, held.Kind, Units: 1, Grows: false).Component.Sizing(where with { IsHeld = true })));
            }
        }
        foreach (var edge in edges) {
            Stand(edge.Lead, edge.Form, edge.Grid);
            Stand([.. edge.Parts.Leading.Concat(edge.Parts.Trailing).SelectMany(item => item.Pieces())], edge.Form, edge.Grid, spansRows: true);
            foreach (var item in edge.Parts.Head.Concat(edge.Parts.Body).Concat(edge.Parts.Foot))
                Stand(item.Pieces(), item is LayoutRow && !edge.Form.IsRail ? LayoutForm.Row : edge.Form, edge.Grid);
        }
        foreach (var row in corners.Select(corner => corner.Row).OfType<LayoutRow>()) Stand(row.Pieces(), LayoutForm.Row, barGrid.Facts);
        return sizings;
    }

    #endregion
}
