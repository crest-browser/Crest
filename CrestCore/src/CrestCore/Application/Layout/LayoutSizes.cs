using CrestCore.Contracts;

namespace CrestCore.Application;

/// The sizes a device's layouts stand on, in points: how wide a side starts
/// and in how many columns, how far those keep from its ends, and how narrow
/// and how wide a side may stand. A platform names its own, so one set of
/// rules lays out a window for a pointer and for a finger.
internal sealed class LayoutSizes {
    #region Static Variables

    /// The sizes made for a pointer.
    public static readonly LayoutSizes Pointer = new(standardSide: LayoutEdge.StandardSideWidth, standardCount: LayoutGrid.StandardCount,
        designedGap: LayoutGrid.DesignedGap, inset: LayoutGrid.Inset, rail: LayoutEdge.RailMinimumWidth, leastWide: LayoutEdge.WideMinimumWidth,
        mostWide: LayoutEdge.WideMaximumWidth);

    #endregion

    #region Variables

    /// The width a wide side starts at.
    public double StandardSide { get; }

    /// The gap between columns at the standard spacing.
    public double DesignedGap { get; }

    /// How far the columns stand in from each end of a side or a bar.
    public double Inset { get; }

    /// How wide a rail settles.
    public double Rail { get; }

    /// The narrowest and the widest a wide side is.
    public double LeastWide { get; }
    public double MostWide { get; }

    /// A column's width in the standard side at the standard spacing.
    public double DesignedColumn { get; }

    #endregion

    #region Constructors

    private LayoutSizes(double standardSide, int standardCount, double designedGap, double inset, double rail, double leastWide, double mostWide) {
        StandardSide = standardSide;
        DesignedGap = designedGap;
        Inset = inset;
        Rail = rail;
        LeastWide = leastWide;
        MostWide = mostWide;
        DesignedColumn = (standardSide - 2 * inset - (standardCount - 1) * designedGap) / standardCount;
    }

    #endregion

    #region Actions - Making

    /// The columns these sizes give, `gap` apart.
    public LayoutColumns Columns(double gap) => new(this, gap);

    #endregion
}
