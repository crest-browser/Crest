using CrestCore.Application;

namespace CrestCore.Contracts;

/// A page zoom adjustment: one step up, one step down, or back to the device's
/// default zoom. The same levels are offered by the platform settings.
internal sealed class PageZoomStep {
    #region Static Variables

    /// The zoom levels the zoom commands step through and Settings offers.
    public static readonly IReadOnlyList<double> Levels = [0.5, 0.67, 0.8, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0];

    public static readonly PageZoomStep In = new(
        resets: false,
        nextFactor: (current, _) => NextUp(current));

    public static readonly PageZoomStep Out = new(
        resets: false,
        nextFactor: (current, _) => NextDown(current));

    public static readonly PageZoomStep Reset = new(
        resets: true,
        nextFactor: (_, defaultZoom) => defaultZoom);

    #endregion

    #region Variables

    private readonly Func<double, double, double> nextFactor;
    private readonly bool resets;

    #endregion

    #region Constructors

    private PageZoomStep(bool resets, Func<double, double, double> nextFactor) {
        this.resets = resets;
        this.nextFactor = nextFactor;
    }

    #endregion

    #region Actions - Stepping

    /// The zoom factor this step reaches from `current` with device default
    /// `defaultZoom`, or null when the step changes nothing and does not apply
    /// unchanged.
    public double? Target(double current, double defaultZoom) {
        double next = nextFactor(current, defaultZoom);
        if (!resets && PagePreferences.SameZoom(next, current)) return null;
        return next;
    }

    /// The whole-number percentage shown in the zoom indicator for `factor`.
    public static int Percent(double factor) => (int)Math.Round(factor * 100.0, MidpointRounding.AwayFromZero);

    /// Whether the step changes the size of the page `place` names, which is
    /// true of one whose engine doesn't zoom, for its own need to say.
    internal bool HasRoom(CommandPlace place) {
        double defaultZoom = place.App.Device.Pages.DefaultZoom;
        return place.CommandPage is not { } page || Target(page.CurrentZoom(place.App, defaultZoom), defaultZoom) is not null;
    }

    /// Steps the command page's zoom in `turn`, persisting the host's zoom in
    /// the page's profile when it shows an HTTP(S) site and requesting
    /// `ApplyPageZoom` from the host page.
    internal void Apply(CommandTurn turn) {
        if (turn.Place.CommandPage is not { } page) return;
        double defaultZoom = turn.App.Device.Pages.DefaultZoom;
        double current = page.CurrentZoom(turn.App, defaultZoom);
        if (Target(current, defaultZoom) is not { } next) return;
        if (page.DocumentAddress is { } address && SiteZoomLedger.Host(address) is not null
            && SiteZoomLedger.Allows(next) && turn.App.Pages.Shown(page.Page) is { } space
            && space.ProfileId == page.ProfileId) {
            turn.Commit(new SetSiteZoom(page.Id, address, resets ? null : next));
        }
        turn.Request(new ApplyPageZoom(page.Id, next, Percent(next)));
    }

    private static double NextUp(double current) {
        foreach (double level in Levels) {
            if (level > current + PagePreferences.ZoomTolerance) return level;
        }
        return Math.Max(current, Levels[^1]);
    }

    private static double NextDown(double current) {
        for (int index = Levels.Count - 1; index >= 0; index--) {
            if (Levels[index] < current - PagePreferences.ZoomTolerance) return Levels[index];
        }
        return Math.Min(current, Levels[0]);
    }

    #endregion
}
