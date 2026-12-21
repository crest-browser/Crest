namespace CrestCore.Contracts;

/// A rectangle in the window, in points from the window's top-left corner,
/// which the core gives every edge, corner, component and the page.
public sealed record LayoutFrame(double X, double Y, double Width, double Height) {
    #region Static Variables

    public static readonly LayoutFrame Zero = new(0, 0, 0, 0);

    #endregion

    #region Variables

    public double MaxX => X + Width;

    public double MaxY => Y + Height;

    #endregion

    #region Actions - Shaping

    /// The frame drawn in by `top`, `leading`, `bottom` and `trailing`, never
    /// narrower or shorter than nothing.
    public LayoutFrame Inset(double top = 0, double leading = 0, double bottom = 0, double trailing = 0) =>
        new(X + leading, Y + top, Math.Max(0, Width - leading - trailing), Math.Max(0, Height - top - bottom));

    /// The frame's first `length` points across it, from its leading end.
    public LayoutFrame Leading(double length) => this with { Width = Math.Min(Width, Math.Max(0, length)) };

    /// The frame's last `length` points across it, at its trailing end.
    public LayoutFrame Trailing(double length) {
        var width = Math.Min(Width, Math.Max(0, length));
        return new(MaxX - width, Y, width, Height);
    }

    /// The frame's first `length` points down it, from its top.
    public LayoutFrame Top(double length) => this with { Height = Math.Min(Height, Math.Max(0, length)) };

    /// A frame `height` tall in the middle of this one, as wide.
    public LayoutFrame CenteredDown(double height) {
        var shown = Math.Min(Height, Math.Max(0, height));
        return new(X, Y + (Height - shown) / 2, Width, shown);
    }

    /// The frame's last `length` points down it, at its bottom.
    public LayoutFrame Bottom(double length) {
        var height = Math.Min(Height, Math.Max(0, length));
        return new(X, MaxY - height, Width, height);
    }

    #endregion
}
