namespace CrestCore.Contracts;

/// What the command palette accepts and where it opens addresses.
internal sealed class PaletteRules {
    #region Variables

    /// Whether the palette offers the address a person copied when it opens,
    /// which a person turns on or off, where the platform reads its
    /// pasteboard as the palette opens. The core's own rule, which no
    /// platform reads.
    internal bool SupportsPasteAndGo { get; }

    /// The Mac offers Quick Window in BrowserRootCommandPaletteLayer.swift:44.
    /// Mobile has only here and tabs in MobileBrowserCommandPaletteLayer.swift:42.
    /// Windows offers only tab and split alternates in palette-model.ts:220–224.
    internal bool OffersQuickWindowOpening { get; }

    /// The Mac offers Split View in BrowserRootCommandPaletteLayer.swift:44.
    /// Mobile has only here and tabs in MobileBrowserCommandPaletteLayer.swift:42.
    /// Windows offers split with a source tab in palette-model.ts:223.
    internal bool OffersSplitOpening { get; }

    #endregion

    #region Constructors

    /// Sets the rules for one platform.
    internal PaletteRules(bool supportsPasteAndGo, bool offersQuickWindowOpening, bool offersSplitOpening) {
        SupportsPasteAndGo = supportsPasteAndGo;
        OffersQuickWindowOpening = offersQuickWindowOpening;
        OffersSplitOpening = offersSplitOpening;
    }

    #endregion
}
