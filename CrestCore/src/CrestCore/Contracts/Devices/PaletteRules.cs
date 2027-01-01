using CrestCore.Application;

namespace CrestCore.Contracts;

/// What the command palette accepts and where it opens addresses.
internal sealed class PaletteRules {
    #region Variables

    private readonly Func<CommandPlace, bool> dismissesOnNewTab;

    /// Whether the palette offers the address a person copied when it opens,
    /// which a person turns on or off, where the platform reads its pasteboard
    /// as the palette opens.
    internal bool SupportsPasteAndGo { get; }

    /// An attached Quick Window handles tab and Space selections in its host.
    internal bool HandsOffSelections { get; }

    /// Whether the palette can open an address in a Quick Window.
    internal bool OffersQuickWindowOpening { get; }

    /// Whether the palette can open an address in a split beside the current
    /// tab.
    internal bool OffersSplitOpening { get; }

    /// Whether the host offers a foreground or background alternate without a source tab.
    internal bool OffersTabOpeningWithoutSource { get; }

    /// Whether the host's Settings presenter can open the expanded Appearance page directly.
    internal bool OffersExpandedAppearanceSettings { get; }

    #endregion

    #region Constructors

    /// Sets the rules for one platform.
    internal PaletteRules(Func<CommandPlace, bool> dismissesOnNewTab, bool supportsPasteAndGo, bool offersQuickWindowOpening,
        bool offersSplitOpening, bool offersTabOpeningWithoutSource = false, bool offersExpandedAppearanceSettings = false,
        bool handsOffSelections = false) {
        this.dismissesOnNewTab = dismissesOnNewTab;
        SupportsPasteAndGo = supportsPasteAndGo;
        HandsOffSelections = handsOffSelections;
        OffersQuickWindowOpening = offersQuickWindowOpening;
        OffersSplitOpening = offersSplitOpening;
        OffersTabOpeningWithoutSource = offersTabOpeningWithoutSource;
        OffersExpandedAppearanceSettings = offersExpandedAppearanceSettings;
    }

    #endregion

    #region Actions - Opening

    internal PlatformAction NewTab(CommandPlace place) {
        if (!place.IsShownSpaceLocked && place.ShownTab is { } tab && tab.Surface == TabSurface.StartPage)
            return new OpenNewTabPalette(tab.Id);
        return dismissesOnNewTab(place) ? new DismissPalette() : new OpenNewTabPalette(null);
    }

    #endregion
}
