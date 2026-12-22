using CrestCore.Application;

namespace CrestCore.Contracts;

/// What `Layout` says of its own pieces whatever window draws it: which side
/// is the sidebar, and which pieces no row folds away.
public sealed record DescribeLayout(DeviceLayout Layout) : StandaloneQuery<LayoutDescription> {
    #region Actions - Answering

    internal override LayoutDescription Answer(StandaloneContext context) =>
        new(Layout.Sidebar?.Edge, [.. Layout.Pieces().Where(Layout.KeepsInView).Select(piece => piece.Id)]);

    #endregion
}
